// On-device multi-stage Food Computer Vision & Offline Label OCR Engine
// Runs quantized ONNX neural networks locally via onnxruntime-web (WebGPU -> WASM SIMD)
// with zero internet dependency once models are cached in IndexedDB.

import {
  VerifiedNutritionResolver,
  calculateWithUncertainty
} from './foodVision.js';
import {
  analyzeMultiAngleProfiles,
  assessImageQuality,
  dataUrlToCanvas,
  detectPlateAndSegmentRegions,
  distributeMassByPhysics,
  makeCenterFocusCanvas,
  normalizeFoodCanvas
} from './visionSegmentation.js';
import {
  clearModelCache,
  downloadAndCacheModel,
  findSimilarPersonalMeals,
  getCachedModelStats,
  getPersonalMemoryCount
} from './visionStorage.js';

const ORT_VERSION = '1.21.0';
const ORT_CDN_ESM = `https://cdn.jsdelivr.net/npm/onnxruntime-web@${ORT_VERSION}/dist/ort.min.mjs`;
const ORT_WASM_BASE = `https://cdn.jsdelivr.net/npm/onnxruntime-web@${ORT_VERSION}/dist/`;
const TESSERACT_CDN_ESM = 'https://cdn.jsdelivr.net/npm/tesseract.js@5.1.1/dist/tesseract.esm.min.js';

const SEGMENT_COLORS = ['#FF4528', '#10B981', '#3B82F6', '#F59E0B', '#A855F7'];

let ortPromise = null;
let metaCache = null;
let taxonomyCache = null;
let primaryProtoCache = null;
let secondaryProtoCache = null;

const sessionPromises = new Map();
let activeBackend = 'pending';

/**
 * Pure IEEE-754 binary16 -> Float32 decoder (universal iOS Safari + Chromium support).
 */
export function decodeFloat16Array(arrayBuffer) {
  const u16 = new Uint16Array(arrayBuffer);
  const out = new Float32Array(u16.length);
  for (let i = 0; i < u16.length; i += 1) {
    const h = u16[i];
    const sign = (h & 0x8000) << 16;
    const exp = (h & 0x7C00) >> 10;
    const frac = h & 0x03FF;
    let f;
    if (exp === 0) {
      if (frac === 0) f = sign ? -0 : 0;
      else f = (sign ? -1 : 1) * Math.pow(2, -14) * (frac / 1024);
    } else if (exp === 31) {
      f = frac === 0 ? (sign ? -Infinity : Infinity) : NaN;
    } else {
      f = (sign ? -1 : 1) * Math.pow(2, exp - 15) * (1 + frac / 1024);
    }
    out[i] = f;
  }
  return out;
}

async function getORT() {
  if (!ortPromise) {
    ortPromise = import(ORT_CDN_ESM).then((mod) => {
      const ort = mod.default?.InferenceSession ? mod.default : mod;
      ort.env.wasm.wasmPaths = ORT_WASM_BASE;
      ort.env.wasm.simd = true;
      // Multi-threaded WASM requires Cross-Origin-Isolation headers; GitHub Pages uses 1 thread safely
      ort.env.wasm.numThreads = self.crossOriginIsolated ? Math.min(4, navigator.hardwareConcurrency || 2) : 1;
      ort.env.logLevel = 'error';
      return ort;
    });
  }
  return ortPromise;
}

export async function loadVisionMetadata() {
  if (!metaCache || !taxonomyCache) {
    const [meta, tax] = await Promise.all([
      fetch('./data/food_prototypes_meta.json').then(r => r.json()),
      fetch('./data/food_taxonomy.json').then(r => r.json())
    ]);
    metaCache = meta;
    taxonomyCache = tax;
  }
  return { meta: metaCache, taxonomy: taxonomyCache };
}

async function getPrimaryPrototypes(meta) {
  if (primaryProtoCache) return primaryProtoCache;
  const buf = await fetch('./data/food_prototypes_f16.bin').then(r => r.arrayBuffer());
  primaryProtoCache = decodeFloat16Array(buf);
  return primaryProtoCache;
}

async function getSecondaryPrototypes(meta) {
  if (secondaryProtoCache) return secondaryProtoCache;
  const url = meta.secondaryEncoder?.protoBin || './data/food_prototypes_siglip2_f16.bin';
  const buf = await fetch(url).then(r => r.arrayBuffer());
  secondaryProtoCache = decodeFloat16Array(buf);
  return secondaryProtoCache;
}

async function getOrCreateSession(cacheKey, url, minBytes, onProgress = null, graphOptimizationLevel = 'all') {
  if (sessionPromises.has(cacheKey)) return sessionPromises.get(cacheKey);
  const p = (async () => {
    const ort = await getORT();
    const modelBuffer = await downloadAndCacheModel(cacheKey, url, onProgress, minBytes);
    const hasWebGPU = typeof navigator !== 'undefined' && 'gpu' in navigator;
    const epCandidates = hasWebGPU ? [['webgpu', 'wasm'], ['wasm']] : [['wasm']];

    let lastErr;
    for (const eps of epCandidates) {
      try {
        const sess = await ort.InferenceSession.create(modelBuffer, {
          executionProviders: eps,
          graphOptimizationLevel
        });
        activeBackend = eps[0] === 'webgpu' && hasWebGPU ? 'WebGPU / WASM' : 'WASM SIMD';
        return { ort, sess };
      } catch (e) {
        lastErr = e;
      }
    }
    throw lastErr || new Error(`Не удалось инициализировать ONNX-сессию ${cacheKey}`);
  })().catch((err) => {
    sessionPromises.delete(cacheKey);
    throw err;
  });
  sessionPromises.set(cacheKey, p);
  return p;
}

/**
 * Preprocesses a Canvas into an NCHW Float32 tensor matching model inputSize, mean & std.
 */
function canvasToTensor(ort, canvas, size, mean, std) {
  const work = document.createElement('canvas');
  work.width = size;
  work.height = size;
  const ctx = work.getContext('2d');

  // Fit shortest dimension square center crop (94%) for clean aspect geometry
  const sw = canvas.width;
  const sh = canvas.height;
  const m = Math.min(sw, sh);
  const cropM = Math.max(16, Math.round(m * 0.94));
  const sx = Math.max(0, Math.floor((sw - cropM) / 2));
  const sy = Math.max(0, Math.floor((sh - cropM) / 2));
  ctx.drawImage(canvas, sx, sy, cropM, cropM, 0, 0, size, size);

  const { data } = ctx.getImageData(0, 0, size, size);
  const area = size * size;
  const floats = new Float32Array(3 * area);
  const m0 = mean[0], m1 = mean[1], m2 = mean[2];
  const s0 = std[0], s1 = std[1], s2 = std[2];

  for (let i = 0, p = 0; i < area; i += 1, p += 4) {
    floats[i] = (data[p] / 255 - m0) / s0;
    floats[area + i] = (data[p + 1] / 255 - m1) / s1;
    floats[2 * area + i] = (data[p + 2] / 255 - m2) / s2;
  }
  return new ort.Tensor('float32', floats, [1, 3, size, size]);
}

function l2Normalize(vec) {
  let s = 0;
  for (let i = 0; i < vec.length; i += 1) s += vec[i] * vec[i];
  const inv = 1 / Math.max(Math.sqrt(s), 1e-8);
  const out = new Float32Array(vec.length);
  for (let i = 0; i < vec.length; i += 1) out[i] = vec[i] * inv;
  return out;
}

function matVecDots(protoMat, rows, dim, vec) {
  const scores = new Float32Array(rows);
  for (let r = 0; r < rows; r += 1) {
    const base = r * dim;
    let sum = 0;
    for (let c = 0; c < dim; c += 1) {
      sum += protoMat[base + c] * vec[c];
    }
    scores[r] = sum;
  }
  return scores;
}

function zScore(arr) {
  let mean = 0;
  for (let i = 0; i < arr.length; i += 1) mean += arr[i];
  mean /= Math.max(arr.length, 1);
  let v = 0;
  for (let i = 0; i < arr.length; i += 1) v += (arr[i] - mean) ** 2;
  const std = Math.max(1e-6, Math.sqrt(v / Math.max(arr.length, 1)));
  const out = new Float32Array(arr.length);
  for (let i = 0; i < arr.length; i += 1) out[i] = (arr[i] - mean) / std;
  return out;
}

async function runImageEncoder(sessBundle, encoderCfg, canvas) {
  const { ort, sess } = sessBundle;
  const inputName = sess.inputNames[0];
  const tensor = canvasToTensor(ort, canvas, encoderCfg.inputSize, encoderCfg.mean, encoderCfg.std);
  try {
    const outputs = await sess.run({ [inputName]: tensor });
    const rawVec = outputs.image_embeds || outputs.pooler_output || outputs[sess.outputNames[0]];
    const vec = l2Normalize(rawVec.data);
    for (const val of Object.values(outputs)) {
      if (val && typeof val.dispose === 'function') val.dispose();
    }
    return vec;
  } finally {
    if (tensor && typeof tensor.dispose === 'function') tensor.dispose();
  }
}

async function runSwinSpecialist(sessBundle, specCfg, canvas) {
  const { ort, sess } = sessBundle;
  const inputName = sess.inputNames[0];
  const tensor = canvasToTensor(ort, canvas, specCfg.inputSize, specCfg.mean, specCfg.std);
  try {
    const outputs = await sess.run({ [inputName]: tensor });
    const logits = outputs.logits?.data || outputs[sess.outputNames[0]]?.data;
    let maxL = -Infinity;
    for (let i = 0; i < logits.length; i += 1) if (logits[i] > maxL) maxL = logits[i];
    const probs = new Float32Array(logits.length);
    let sum = 0;
    for (let i = 0; i < logits.length; i += 1) {
      const e = Math.exp(logits[i] - maxL);
      probs[i] = e;
      sum += e;
    }
    for (let i = 0; i < probs.length; i += 1) probs[i] /= sum || 1;
    for (const val of Object.values(outputs)) {
      if (val && typeof val.dispose === 'function') val.dispose();
    }
    return probs;
  } finally {
    if (tensor && typeof tensor.dispose === 'function') tensor.dispose();
  }
}

async function runYolosDetector(sessBundle, canvas) {
  const { ort, sess } = sessBundle;
  const inputName = sess.inputNames[0];
  const tensor = canvasToTensor(ort, canvas, 384, [0.485, 0.456, 0.406], [0.229, 0.224, 0.225]);
  // Relevant COCO class IDs for tableware/food (44 bottle, 46 wine glass, 47 cup, 50 bowl, 52 banana..61 cake)
  const FOOD_OR_PLATE_COCO = new Set([44, 46, 47, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61]);
  try {
    const outputs = await sess.run({ [inputName]: tensor });
    const logits = outputs.logits?.data;
    const boxes = outputs.pred_boxes?.data;
    const dims = outputs.logits?.dims || [1, 100, 92];
    const numQ = dims[1];
    const numC = dims[2];
    const detections = [];
    for (let q = 0; q < numQ; q += 1) {
      const off = q * numC;
      let maxL = -Infinity;
      for (let c = 0; c < numC; c += 1) if (logits[off + c] > maxL) maxL = logits[off + c];
      let sum = 0;
      for (let c = 0; c < numC; c += 1) sum += Math.exp(logits[off + c] - maxL);
      let bestC = 0;
      let bestP = 0;
      for (let c = 0; c < numC - 1; c += 1) {
        const p = Math.exp(logits[off + c] - maxL) / sum;
        if (p > bestP) {
          bestP = p;
          bestC = c;
        }
      }
      if (bestP >= 0.42 && FOOD_OR_PLATE_COCO.has(bestC)) {
        const boff = q * 4;
        const cx = boxes[boff], cy = boxes[boff + 1], bw = boxes[boff + 2], bh = boxes[boff + 3];
        detections.push({
          cocoId: bestC,
          score: bestP,
          bbox: [
            Math.max(0, cx - bw / 2),
            Math.max(0, cy - bh / 2),
            Math.min(1, cx + bw / 2),
            Math.min(1, cy + bh / 2)
          ]
        });
      }
    }
    for (const val of Object.values(outputs)) {
      if (val && typeof val.dispose === 'function') val.dispose();
    }
    return detections;
  } catch {
    return [];
  } finally {
    if (tensor && typeof tensor.dispose === 'function') tensor.dispose();
  }
}

export async function getEngineStatus() {
  const [{ meta }, modelStats, memoryCount] = await Promise.all([
    loadVisionMetadata(),
    getCachedModelStats(),
    getPersonalMemoryCount()
  ]);
  const primaryKey = `vis_${meta.encoder.key}`;
  const secondaryKey = `vis_${meta.secondaryEncoder?.key || 'siglip2'}`;
  const swinKey = 'spec_swin_food101';
  const detKey = 'det_yolos_tiny';

  return {
    primaryCached: modelStats.keys.includes(primaryKey),
    ensembleCached: modelStats.keys.includes(secondaryKey) && modelStats.keys.includes(swinKey),
    detectorCached: modelStats.keys.includes(detKey),
    totalMB: modelStats.totalMB,
    primarySizeMB: meta.encoder.visionSizeMB,
    ensembleExtraMB: Number(((meta.secondaryEncoder?.visionSizeMB || 60.3) + (meta.specialist?.modelSizeMB || 57.6) + (meta.detector?.modelSizeMB || 9.2)).toFixed(1)),
    memoryCount,
    runtimeBackend: activeBackend === 'pending' ? (typeof navigator !== 'undefined' && 'gpu' in navigator ? 'WebGPU готов' : 'WASM SIMD') : activeBackend
  };
}

export async function preloadVisionModels({ includeEnsemble = false, onProgress = null } = {}) {
  const { meta } = await loadVisionMetadata();
  await getPrimaryPrototypes(meta);
  await getOrCreateSession(`vis_${meta.encoder.key}`, meta.encoder.visionUrl, 5_000_000, onProgress, meta.encoder.graphOpt || 'all');

  if (includeEnsemble) {
    await getSecondaryPrototypes(meta);
    if (meta.secondaryEncoder) {
      await getOrCreateSession(`vis_${meta.secondaryEncoder.key}`, meta.secondaryEncoder.visionUrl, 10_000_000, onProgress, meta.secondaryEncoder.graphOpt || 'all');
    }
    if (meta.specialist) {
      await getOrCreateSession('spec_swin_food101', meta.specialist.modelUrl, 10_000_000, onProgress, 'all');
    }
    if (meta.detector) {
      await getOrCreateSession('det_yolos_tiny', meta.detector.modelUrl, 2_000_000, onProgress, 'all');
    }
  }
  return getEngineStatus();
}

export async function clearAllCachedVisionModels() {
  sessionPromises.clear();
  return clearModelCache();
}

/**
 * Full 5-stage On-Device Offline Food Recognition Pipeline.
 */
export async function analyzeFoodPhotoLocal({
  imageDataUrl,
  sideImageDataUrl = '',
  sideImageDataUrls = [],
  totalGrams = 300,
  cookingMethodHint = 'unknown',
  allFoods = [],
  mode = 'offline',
  allowSelfLearning = true,
  onProgress = null
}) {
  const tStart = performance.now();
  const { meta, taxonomy } = await loadVisionMetadata();
  const clsMap = new Map(taxonomy.classes.map(c => [c.id, c]));
  const numCls = meta.classIds.length;
  const numCook = meta.cookingProbeIds.length;
  const numSpec = meta.specialProbeIds.length;
  const totalRows = meta.rows;
  const dim = meta.dim;
  const cal = meta.calibration || {
    intercept: 0.19,
    wMargin: 0.95,
    wSim: 0.60,
    wAgree: 0.70,
    primaryWeight: 0.32,
    secondaryWeight: 0.68,
    specialistMinProb: 0.72,
    specialistBoost: 0.30,
    disagreeConfCap: 0.72,
    uncertainThreshold: 0.65,
    ambiguousMargin: 0.38,
    confusableMargin: 0.55
  };

  // Stage 1: Preprocessing, quality & adaptive low-light / white-balance correction
  const rawCanvas = await dataUrlToCanvas(imageDataUrl, 768);
  const quality = assessImageQuality(rawCanvas);
  const normCanvas = normalizeFoodCanvas(rawCanvas, quality);

  // Optional 2nd/3rd angle photo mound profiles
  let sideProfile = null;
  const extraSideUrls = [
    ...(Array.isArray(sideImageDataUrls) ? sideImageDataUrls : []),
    ...(sideImageDataUrl ? [sideImageDataUrl] : [])
  ].filter((u, idx, arr) => u && arr.indexOf(u) === idx);
  if (extraSideUrls.length) {
    try {
      const sideCanvases = await Promise.all(extraSideUrls.slice(0, 2).map(u => dataUrlToCanvas(u, 384)));
      sideProfile = analyzeMultiAngleProfiles(sideCanvases);
    } catch {}
  }

  // Load primary encoder (+ ensemble models if maxAccuracy or already cached)
  const status = await getEngineStatus();
  const useEnsemble = mode === 'maxAccuracy' || (mode === 'hybrid' && status.ensembleCached);
  const primaryProto = await getPrimaryPrototypes(meta);
  const primarySess = await getOrCreateSession(`vis_${meta.encoder.key}`, meta.encoder.visionUrl, 5_000_000, onProgress, meta.encoder.graphOpt || 'all');

  let secondarySess = null;
  let secondaryProto = null;
  let swinSess = null;
  let detectorSess = null;

  if (useEnsemble) {
    if (onProgress) onProgress({ key: 'ensemble', pct: 35, loaded: 0, total: 100 });
    secondaryProto = await getSecondaryPrototypes(meta);
    secondarySess = await getOrCreateSession(`vis_${meta.secondaryEncoder.key}`, meta.secondaryEncoder.visionUrl, 10_000_000, onProgress, meta.secondaryEncoder.graphOpt || 'all');
    swinSess = await getOrCreateSession('spec_swin_food101', meta.specialist.modelUrl, 10_000_000, onProgress, 'all');
    detectorSess = await getOrCreateSession('det_yolos_tiny', meta.detector.modelUrl, 2_000_000, onProgress, 'all');
  } else if (status.detectorCached && meta.detector) {
    detectorSess = await getOrCreateSession('det_yolos_tiny', meta.detector.modelUrl, 2_000_000, onProgress, 'all');
  }

  // Stage 2: Optional YOLOS object detector + Lab plate/region segmentation (up to 5 components)
  const detectorBoxes = detectorSess ? await runYolosDetector(detectorSess, normCanvas) : [];
  const regions = detectPlateAndSegmentRegions(normCanvas, { detectorBoxes, maxRegions: 5 });

  // Food-101 alias lookup
  const f101ToTax = new Map();
  for (const cl of taxonomy.classes) {
    for (const al of cl.food101Aliases || []) f101ToTax.set(al, cl.id);
  }

  // Stage 3 & 4: Classification + Multi-Crop TTA + Re-analysis & Platt Calibration
  async function scoreCanvas(canvas, { useTta = false } = {}) {
    const embFull = await runImageEncoder(primarySess, meta.encoder, canvas);
    let emb = embFull;
    let rawSims = matVecDots(primaryProto, totalRows, dim, emb);
    let clsZ = zScore(rawSims.subarray(0, numCls));
    let cropTop1Idx = -1;

    if (useTta) {
      const tightCanvas = makeCenterFocusCanvas(canvas, 0.78);
      const embCrop = await runImageEncoder(primarySess, meta.encoder, tightCanvas);
      const cropSims = matVecDots(primaryProto, numCls, dim, embCrop);
      cropTop1Idx = 0;
      for (let i = 1; i < numCls; i += 1) if (cropSims[i] > cropSims[cropTop1Idx]) cropTop1Idx = i;
      const blended = new Float32Array(dim);
      for (let i = 0; i < dim; i += 1) blended[i] = 0.65 * embFull[i] + 0.35 * embCrop[i];
      emb = l2Normalize(blended);
      rawSims = matVecDots(primaryProto, totalRows, dim, emb);
      clsZ = zScore(rawSims.subarray(0, numCls));
    }

    // Check cooking probes
    const cookSims = rawSims.subarray(numCls, numCls + numCook);
    let bestCookIdx = 0;
    for (let i = 1; i < cookSims.length; i += 1) if (cookSims[i] > cookSims[bestCookIdx]) bestCookIdx = i;
    const detectedCooking = meta.cookingProbeIds[bestCookIdx] || 'mixed';

    // Check packaged & non-food OOD probes
    const specOffset = numCls + numCook;
    let maxClsSim = -Infinity;
    let primTop1 = 0;
    for (let i = 0; i < numCls; i += 1) {
      if (rawSims[i] > maxClsSim) {
        maxClsSim = rawSims[i];
        primTop1 = i;
      }
    }
    const pkgSim = rawSims[specOffset];
    const oodSim = rawSims[specOffset + 1];
    const isPackaged = pkgSim > maxClsSim - 0.005;
    const isNonFood = oodSim > maxClsSim + 0.015;

    const combined = new Float32Array(numCls);
    let modelsAgree = cropTop1Idx >= 0 ? cropTop1Idx === primTop1 : true;
    if (secondarySess && secondaryProto) {
      const emb2 = await runImageEncoder(secondarySess, meta.secondaryEncoder, canvas);
      const raw2 = matVecDots(secondaryProto, meta.rows, meta.secondaryEncoder.dim, emb2);
      const clsZ2 = zScore(raw2.subarray(0, numCls));
      let secTop1 = 0;
      for (let i = 1; i < numCls; i += 1) if (clsZ2[i] > clsZ2[secTop1]) secTop1 = i;
      modelsAgree = primTop1 === secTop1;
      const wP = cal.primaryWeight ?? 0.32;
      const wS = cal.secondaryWeight ?? 0.68;
      for (let i = 0; i < numCls; i += 1) combined[i] = wP * clsZ[i] + wS * clsZ2[i];
    } else {
      for (let i = 0; i < numCls; i += 1) combined[i] = clsZ[i];
    }

    if (swinSess && !isNonFood) {
      const probs = await runSwinSpecialist(swinSess, meta.specialist, canvas);
      const id2lbl = meta.specialist.id2label || {};
      const minP = cal.specialistMinProb ?? 0.72;
      const boostW = cal.specialistBoost ?? 0.30;
      const boostByCid = new Map();
      for (let i = 0; i < probs.length; i += 1) {
        if (probs[i] > minP) {
          const cid = f101ToTax.get(id2lbl[String(i)]);
          if (cid) boostByCid.set(cid, Math.max(boostByCid.get(cid) || 0, probs[i]));
        }
      }
      for (let i = 0; i < numCls; i += 1) {
        const b = boostByCid.get(meta.classIds[i]);
        if (b) combined[i] += boostW * b;
      }
    }

    // Stage-4 Region Re-Analysis if top-1 margin is ambiguous
    let idxs = Array.from({ length: numCls }, (_, i) => i).sort((a, b) => combined[b] - combined[a]);
    let margin = combined[idxs[0]] - combined[idxs[1]];
    if (!useTta && margin < (cal.ambiguousMargin ?? 0.38) && canvas.width >= 48 && canvas.height >= 48) {
      const innerCanvas = makeCenterFocusCanvas(canvas, 0.72);
      const embInner = await runImageEncoder(primarySess, meta.encoder, innerCanvas);
      const innerZ = zScore(matVecDots(primaryProto, numCls, dim, embInner));
      for (let i = 0; i < numCls; i += 1) combined[i] = 0.72 * combined[i] + 0.28 * innerZ[i];
      idxs = Array.from({ length: numCls }, (_, i) => i).sort((a, b) => combined[b] - combined[a]);
      margin = combined[idxs[0]] - combined[idxs[1]];
    }

    // Personal self-learning k-NN memory check
    let personalHit = null;
    if (allowSelfLearning) {
      const hits = await findSimilarPersonalMeals(emb, 1);
      if (hits.length && hits[0].similarity >= 0.86) personalHit = hits[0];
    }

    const top15 = idxs.slice(0, 15);
    const maxZ = combined[top15[0]];
    let zExpSum = 0;
    const exps = top15.map(idx => {
      const e = Math.exp((combined[idx] - maxZ) * 1.15);
      zExpSum += e;
      return e;
    });

    // Platt logistic confidence calibration (empirically fitted on benchmark_results_v3)
    const logit =
      (cal.intercept ?? 0.19) +
      (cal.wMargin ?? 0.95) * margin +
      (cal.wSim ?? 0.60) * maxClsSim +
      (cal.wAgree ?? 0.70) * (modelsAgree ? 1 : 0);
    let conf1 = 1 / (1 + Math.exp(-Math.max(-20, Math.min(20, logit))));
    if (!modelsAgree && margin < 0.85) {
      conf1 = Math.min(conf1, cal.disagreeConfCap ?? 0.72);
    }
    conf1 = Math.min(0.96, Math.max(0.25, conf1));

    const topTax = clsMap.get(meta.classIds[top15[0]]);
    const secondTax = clsMap.get(meta.classIds[top15[1]]);
    const isConfusablePair = Boolean(
      margin < (cal.confusableMargin ?? 0.55) &&
      (topTax?.confusableWith?.includes(secondTax?.id) || secondTax?.confusableWith?.includes(topTax?.id))
    );
    const needsConfirmation =
      conf1 < (cal.uncertainThreshold ?? 0.65) ||
      isConfusablePair ||
      (!modelsAgree && margin < 0.60);

    return {
      embedding: emb,
      topClasses: top15.slice(0, 5).map((idx, pos) => ({
        classId: meta.classIds[idx],
        tax: clsMap.get(meta.classIds[idx]),
        score: combined[idx],
        prob: Number((exps[pos] / (zExpSum || 1)).toFixed(2))
      })),
      confidence: Number(conf1.toFixed(2)),
      margin: Number(margin.toFixed(2)),
      modelsAgree,
      isConfusablePair,
      needsConfirmation,
      detectedCooking,
      isPackaged,
      isNonFood,
      personalHit
    };
  }

  // Classify full plate (+ TTA multi-crop) and individual segmented regions
  const fullRes = await scoreCanvas(normCanvas, { useTta: true });

  // If strong personal memory hit (>= 0.90) with matching ingredients, offer instant personalized recall!
  if (fullRes.personalHit && fullRes.personalHit.similarity >= 0.90 && fullRes.personalHit.ingredients?.length) {
    const pm = fullRes.personalHit;
    const ingSum = pm.ingredients.reduce((s, x) => s + (Number(x.grams) || 0), 0) || pm.totalGrams || totalGrams;
    const scaledIngs = pm.ingredients.map(x => ({
      ...x,
      relativeShare: (Number(x.grams) || 0) / ingSum
    }));
    const resolved = VerifiedNutritionResolver.resolveAll(scaledIngs, totalGrams, allFoods);
    const savedSegs = Array.isArray(pm.segments) && pm.segments.length ? pm.segments : [];
    const segSum = savedSegs.reduce((s, x) => s + (Number(x.grams) || 0), 0) || ingSum;
    const segs = savedSegs.length
      ? savedSegs.map((s, idx) => {
          const taxItem = clsMap.get(s.classId);
          return {
            id: s.id || `seg_${idx}`,
            idx,
            color: s.color || SEGMENT_COLORS[idx % SEGMENT_COLORS.length],
            classId: s.classId || fullRes.topClasses[0]?.classId || 'personal',
            nameRu: s.nameRu || pm.dishName,
            bbox: s.bbox || regions[idx]?.bbox || [0.1, 0.1, 0.9, 0.9],
            center: s.center || regions[idx]?.center || [500, 500],
            polygon: s.polygon || regions[idx]?.polygon || [[120, 120], [880, 120], [880, 880], [120, 880]],
            areaRatio: s.areaRatio || 1 / savedSegs.length,
            grams: Math.max(1, Math.round(((Number(s.grams) || 0) / segSum) * totalGrams)),
            confidence: Math.min(0.96, Number(pm.similarity.toFixed(2))),
            alternatives: fullRes.topClasses.slice(0, 4).map(t => ({ classId: t.classId, nameRu: t.tax.nameRu })),
            confusable: (taxItem?.confusableWith || []).map(id => clsMap.get(id)).filter(Boolean).map(x => ({ classId: x.id, nameRu: x.nameRu }))
          };
        })
      : [
          {
            id: 'seg_0',
            idx: 0,
            color: SEGMENT_COLORS[0],
            nameRu: pm.dishName,
            classId: fullRes.topClasses[0]?.classId || 'personal',
            bbox: regions[0]?.bbox || [0.1, 0.1, 0.9, 0.9],
            center: regions[0]?.center || [500, 500],
            polygon: regions[0]?.polygon || [[120, 120], [880, 120], [880, 880], [120, 880]],
            areaRatio: 1,
            grams: totalGrams,
            confidence: Math.min(0.96, Number(pm.similarity.toFixed(2))),
            alternatives: fullRes.topClasses.slice(0, 4).map(t => ({ classId: t.classId, nameRu: t.tax.nameRu })),
            confusable: []
          }
        ];
    return {
      source: 'personal_memory',
      runtimeBackend: activeBackend,
      latencyMs: Math.round(performance.now() - tStart),
      dishName: pm.dishName,
      cookingMethod: cookingMethodHint !== 'unknown' ? cookingMethodHint : pm.cookingMethod || fullRes.detectedCooking,
      confidence: segs[0].confidence,
      quality,
      isBlurryOrUnreadable: false,
      isPackagedDetected: fullRes.isPackaged,
      fullEmbedding: fullRes.embedding,
      alternatives: fullRes.topClasses.slice(0, 3).map(t => t.tax.nameRu),
      clarifyingQuestions: ['Узнано по вашей сохранённой истории подтверждений.'],
      segments: segs,
      ingredients: resolved
    };
  }

  // Classify each segmented region to detect multi-component plates vs single unified dishes
  const segResults = [];
  for (let i = 0; i < regions.length; i += 1) {
    const reg = regions[i];
    const rScore = await scoreCanvas(reg.cropCanvas);
    segResults.push({ reg, score: rScore });
  }

  // Merge duplicate regions that predict the exact same food class OR represent a whole composite bowl/soup
  const topFullTax = fullRes.topClasses[0]?.tax;
  const isSingleUnifiedBowl =
    topFullTax &&
    (topFullTax.category === 'soup' ||
      topFullTax.category === 'salad' ||
      topFullTax.category === 'drink' ||
      (topFullTax.components && topFullTax.components.length >= 2 && fullRes.confidence >= 0.56));

  let mergedSegs = [];
  if (isSingleUnifiedBowl && topFullTax.components?.length) {
    // Expand known composite recipe ingredients AND still attach plate contour visually!
    const physicsReady = topFullTax.components.map((comp, idx) => {
      const taxHint = clsMap.get(comp.foodId) || topFullTax;
      return {
        nameRu: comp.nameRu,
        canonicalName: comp.nameRu,
        matchedFoodId: comp.foodId,
        cookingState: comp.cookingState || topFullTax.cookingState,
        areaRatio: comp.share,
        relativeShare: comp.share,
        typicalHeightCm: taxHint.typicalHeightCm || 2.5,
        shapeFactor: taxHint.shapeFactor || 0.78,
        densityGPerCm3: taxHint.densityGPerCm3 || 0.96,
        estHeightFactor: 1.0,
        segIdx: 0
      };
    });
    const weighted = distributeMassByPhysics(physicsReady, totalGrams, sideProfile);
    const resolved = weighted.map((w, idx) => ({
      ...VerifiedNutritionResolver.resolveIngredient(w, allFoods),
      grams: w.grams,
      relativeShare: w.relativeShare,
      segIdx: 0
    }));

    const uBox = [0.1, 0.1, 0.9, 0.9];
    const unifiedPoly = regions[0]?.polygon || [[140, 140], [860, 140], [860, 860], [140, 860]];
    mergedSegs = [
      {
        id: 'seg_0',
        idx: 0,
        color: SEGMENT_COLORS[0],
        classId: topFullTax.id,
        nameRu: topFullTax.nameRu,
        bbox: regions[0]?.bbox || uBox,
        center: regions[0]?.center || [500, 500],
        polygon: unifiedPoly,
        areaRatio: 1,
        grams: totalGrams,
        confidence: fullRes.confidence,
        cookingState: topFullTax.cookingState,
        alternatives: fullRes.topClasses.slice(1, 5).map(t => ({ classId: t.classId, nameRu: t.tax.nameRu })),
        confusable: (topFullTax.confusableWith || []).map(id => clsMap.get(id)).filter(Boolean).map(x => ({ classId: x.id, nameRu: x.nameRu }))
      }
    ];

    const clarifiers = [];
    if (topFullTax.confusableWith?.length) {
      clarifiers.push(`Похожие варианты: ${topFullTax.confusableWith.map(id => clsMap.get(id)?.nameRu).filter(Boolean).join(', ')}.`);
    }
    if (topFullTax.clarifyHidden?.length) {
      clarifiers.push('Уточните наличие масла, сметаны или заправки — они сильно меняют калорийность.');
    }

    return {
      source: useEnsemble ? 'local_ensemble' : 'local_mobileclip',
      runtimeBackend: activeBackend,
      latencyMs: Math.round(performance.now() - tStart),
      dishName: topFullTax.nameRu,
      cookingMethod: cookingMethodHint !== 'unknown' ? cookingMethodHint : fullRes.detectedCooking,
      confidence: fullRes.confidence,
      quality,
      isBlurryOrUnreadable: fullRes.isNonFood,
      unreadableReason: fullRes.isNonFood ? 'На фото не обнаружено блюдо — проверьте кадр или переснимите ближе.' : '',
      isPackagedDetected: fullRes.isPackaged,
      fullEmbedding: fullRes.embedding,
      alternatives: fullRes.topClasses.slice(1, 4).map(t => t.tax.nameRu),
      clarifyingQuestions: clarifiers,
      segments: mergedSegs,
      ingredients: resolved
    };
  }

  // Stage 4 Culinary Coherence & Multi-region Plate Consolidation
  const fullIsSavoryPlate = ['protein', 'carb', 'composite', 'soup', 'salad'].includes(topFullTax?.mealRole);
  const byClassId = new Map();
  for (const { reg, score } of segResults) {
    let ranked = score.topClasses;
    // Suppress illogical dessert/drink false-positives on small regions of a savory plate unless margin is overwhelming
    if (fullIsSavoryPlate && reg.areaRatio < 0.28 && ranked[0]?.tax && (ranked[0].tax.mealRole === 'dessert' || ranked[0].tax.mealRole === 'drink') && (score.margin || 0) < 0.90) {
      const coherent = ranked.filter(t => t.tax && t.tax.mealRole !== 'dessert' && t.tax.mealRole !== 'drink');
      if (coherent.length) ranked = coherent;
    }
    const top = ranked[0];
    if (!top?.tax) continue;
    const cid = top.classId;
    if (byClassId.has(cid)) {
      const prev = byClassId.get(cid);
      prev.areaRatio += reg.areaRatio;
      prev.confidence = Math.max(prev.confidence, score.confidence);
    } else {
      byClassId.set(cid, {
        classId: cid,
        tax: top.tax,
        bbox: reg.bbox,
        center: reg.center,
        polygon: reg.polygon,
        areaRatio: reg.areaRatio,
        estHeightFactor: reg.estHeightFactor,
        confidence: score.confidence,
        alternatives: ranked.slice(1, 5).map(t => ({ classId: t.classId, nameRu: t.tax.nameRu })),
        confusable: (top.tax.confusableWith || []).map(id => clsMap.get(id)).filter(Boolean).map(x => ({ classId: x.id, nameRu: x.nameRu }))
      });
    }
  }

  let items = Array.from(byClassId.values());
  if (!items.length && topFullTax) {
    items = [
      {
        classId: topFullTax.id,
        tax: topFullTax,
        bbox: [0.1, 0.1, 0.9, 0.9],
        center: [500, 500],
        polygon: [[140, 140], [860, 140], [860, 860], [140, 860]],
        areaRatio: 1,
        estHeightFactor: 1,
        confidence: fullRes.confidence,
        alternatives: fullRes.topClasses.slice(1, 5).map(t => ({ classId: t.classId, nameRu: t.tax.nameRu })),
        confusable: []
      }
    ];
  }

  // Stage 5: Physics Density x Height x Shape distribution across detected regions
  const physInput = items.map((it, idx) => ({
    ...it,
    idx,
    nameRu: it.tax.nameRu,
    canonicalName: it.tax.nameRu,
    matchedFoodId: it.tax.foodId || it.tax.components?.[0]?.foodId || null,
    cookingState: it.tax.cookingState,
    typicalHeightCm: it.tax.typicalHeightCm,
    shapeFactor: it.tax.shapeFactor,
    densityGPerCm3: it.tax.densityGPerCm3
  }));
  const distributed = distributeMassByPhysics(physInput, totalGrams, sideProfile);

  mergedSegs = distributed.map((it, idx) => ({
    id: `seg_${idx}`,
    idx,
    color: SEGMENT_COLORS[idx % SEGMENT_COLORS.length],
    classId: it.classId,
    nameRu: it.nameRu,
    bbox: it.bbox,
    center: it.center,
    polygon: it.polygon,
    areaRatio: it.areaRatio,
    grams: it.grams,
    confidence: it.confidence,
    cookingState: it.cookingState,
    alternatives: it.alternatives,
    confusable: it.confusable
  }));

  const resolvedIngredients = distributed.map((it, idx) => {
    const r = VerifiedNutritionResolver.resolveIngredient(it, allFoods);
    r.grams = it.grams;
    r.relativeShare = it.relativeShare;
    r.segIdx = idx;
    r.confidence = it.confidence;
    return r;
  });

  const avgConf = mergedSegs.reduce((s, x) => s + x.confidence, 0) / Math.max(mergedSegs.length, 1);
  const clarifiers = [];
  for (const s of mergedSegs) {
    if (s.confusable?.length) {
      clarifiers.push(`«${s.nameRu}» легко спутать с: ${s.confusable.map(c => c.nameRu).join(', ')}. Нажмите на контур, чтобы уточнить.`);
    }
  }
  if (quality.isBlurry) {
    clarifiers.unshift('Фото немного смазано — проверьте распознанный состав.');
  }

  const dualCandidates = fullRes.topClasses.slice(0, 3).map(t => ({
    classId: t.classId,
    nameRu: t.tax?.nameRu || t.classId,
    prob: t.prob
  }));
  const needsConfirmation = Boolean(fullRes.needsConfirmation || avgConf < (cal.uncertainThreshold ?? 0.65));
  const uncertaintyReason = fullRes.isConfusablePair
    ? `Блюда визуально очень похожи («${dualCandidates[0]?.nameRu}» и «${dualCandidates[1]?.nameRu}») — подтвердите верный вариант.`
    : !fullRes.modelsAgree
    ? 'Кроп и общий кадр дали близкие оценки — проверьте альтернативы ниже.'
    : needsConfirmation
    ? 'Откалиброванная уверенность невысока — рекомендуем подтвердить блюдо или альтернативу.'
    : '';

  const dishTitle =
    mergedSegs.length === 1
      ? mergedSegs[0].nameRu
      : (fullRes.confidence >= 0.65 && topFullTax ? topFullTax.nameRu : mergedSegs.map(s => s.nameRu.split(' ')[0]).slice(0, 3).join(' + '));

  return {
    source: useEnsemble ? 'local_ensemble_v3' : 'local_mobileclip_v3',
    calibrationVersion: meta.version || 3,
    runtimeBackend: activeBackend,
    latencyMs: Math.round(performance.now() - tStart),
    dishName: dishTitle,
    cookingMethod: cookingMethodHint !== 'unknown' ? cookingMethodHint : fullRes.detectedCooking,
    confidence: Number(Math.min(fullRes.confidence, avgConf + 0.08).toFixed(2)),
    modelsAgree: fullRes.modelsAgree,
    needsConfirmation,
    uncertaintyReason,
    dualCandidates,
    quality,
    isBlurryOrUnreadable: fullRes.isNonFood,
    unreadableReason: fullRes.isNonFood ? 'Объект на фото не похож на еду. Попробуйте снять тарелку ближе.' : '',
    isPackagedDetected: fullRes.isPackaged,
    fullEmbedding: fullRes.embedding,
    alternatives: fullRes.topClasses.slice(0, 4).map(t => t.tax.nameRu),
    clarifyingQuestions: clarifiers.slice(0, 3),
    segments: mergedSegs,
    ingredients: resolvedIngredients
  };
}

/**
 * Re-resolves a single segment when user swaps it to an alternative taxonomy class.
 */
export async function resolveTaxonomySwap({ classId, grams, segIdx, allFoods = [] }) {
  const { taxonomy } = await loadVisionMetadata();
  const tax = taxonomy.classes.find(c => c.id === classId);
  if (!tax) return null;
  const matchedFoodId = tax.foodId || tax.components?.[0]?.foodId || null;
  const resolved = VerifiedNutritionResolver.resolveIngredient(
    {
      nameRu: tax.nameRu,
      canonicalName: tax.nameRu,
      matchedFoodId,
      cookingState: tax.cookingState,
      grams
    },
    allFoods
  );
  resolved.grams = grams;
  resolved.segIdx = segIdx;
  return { tax, ingredient: resolved };
}

async function preprocessLabelCanvas(imageDataUrl) {
  const srcCanvas = await dataUrlToCanvas(imageDataUrl, 1200);
  const scale = srcCanvas.width < 900 ? Math.min(2.5, 1100 / Math.max(srcCanvas.width, 1)) : 1;
  const pad = 28;
  const w = Math.round(srcCanvas.width * scale);
  const h = Math.round(srcCanvas.height * scale);
  const out = document.createElement('canvas');
  out.width = w + pad * 2;
  out.height = h + pad * 2;
  const ctx = out.getContext('2d', { willReadFrequently: true });
  ctx.fillStyle = '#ffffff';
  ctx.fillRect(0, 0, out.width, out.height);
  ctx.imageSmoothingEnabled = true;
  ctx.imageSmoothingQuality = 'high';
  ctx.drawImage(srcCanvas, pad, pad, w, h);

  const img = ctx.getImageData(0, 0, out.width, out.height);
  const d = img.data;
  const lums = new Uint8Array(out.width * out.height);
  const hist = new Uint32Array(256);
  for (let i = 0, p = 0; i < d.length; i += 4, p += 1) {
    const y = Math.round(0.299 * d[i] + 0.587 * d[i + 1] + 0.114 * d[i + 2]);
    lums[p] = y;
    hist[y] += 1;
  }
  const totalPx = lums.length;
  let acc = 0;
  let lo = 0;
  let hi = 255;
  for (let i = 0; i < 256; i += 1) {
    acc += hist[i];
    if (acc >= totalPx * 0.02 && lo === 0) lo = i;
    if (acc >= totalPx * 0.98) { hi = i; break; }
  }
  const span = Math.max(24, hi - lo);
  for (let i = 0, p = 0; i < d.length; i += 4, p += 1) {
    const v = Math.max(0, Math.min(255, Math.round(((lums[p] - lo) / span) * 255)));
    d[i] = v;
    d[i + 1] = v;
    d[i + 2] = v;
    d[i + 3] = 255;
  }
  ctx.putImageData(img, 0, 0);
  return out.toDataURL('image/png');
}

/**
 * Runs real in-browser OCR via Tesseract.js (eng+rus) on a packaging nutrition label photo.
 */
export async function runOfflineLabelOCR(imageDataUrl, onProgress = null) {
  const mod = await import(TESSERACT_CDN_ESM);
  const createWorker = mod.createWorker || mod.default?.createWorker;
  if (!createWorker) throw new Error('OCR-библиотека Tesseract не загрузилась');

  const prepUrl = await preprocessLabelCanvas(imageDataUrl).catch(() => imageDataUrl);
  const worker = await createWorker(['eng', 'rus'], 1, {
    logger: (m) => {
      if (onProgress && m.status) {
        onProgress({ pct: Math.round((m.progress || 0) * 100), status: m.status });
      }
    }
  });
  try {
    const { data } = await worker.recognize(prepUrl);
    const text = String(data?.text || '');
    const parsed = parseNutritionLabelText(text);
    return { text, ...parsed };
  } finally {
    await worker.terminate();
  }
}

function foldHomoglyphsToLatin(str) {
  const map = { а: 'a', в: 'b', е: 'e', к: 'k', м: 'm', н: 'h', о: 'o', р: 'p', с: 'c', т: 't', у: 'y', х: 'x', г: 'g', п: 'n', і: 'i' };
  return str.replace(/[авекмнорстухгпі]/g, ch => map[ch] || ch);
}

function foldHomoglyphsToCyrillic(str) {
  const map = { a: 'а', b: 'в', c: 'с', e: 'е', k: 'к', m: 'м', o: 'о', p: 'р', t: 'т', x: 'х', y: 'у' };
  return str.replace(/[abcekmoptxy]/g, ch => map[ch] || ch);
}

export function parseNutritionLabelText(rawText) {
  const txt = String(rawText || '').replace(/\r/g, '\n');
  const baseNorm = txt.toLowerCase().replace(/,/g, '.').replace(/ё/g, 'е');
  const latNorm = foldHomoglyphsToLatin(baseNorm);
  const cyrNorm = foldHomoglyphsToCyrillic(baseNorm);

  const findVal = (patterns) => {
    for (const src of [baseNorm, cyrNorm, latNorm]) {
      for (const re of patterns) {
        const m = src.match(re);
        if (m && m[1]) {
          const v = parseFloat(m[1]);
          if (Number.isFinite(v) && v >= 0 && v <= 1500) return v;
        }
      }
    }
    return null;
  };

  const kcal = findVal([
    /(\d+(?:\.\d+)?)\s*(?:ккал|kcal)/u,
    /(?:энергетическая\s+ценность|калорийность|calories|energy)[^0-9\n]{0,28}?(\d+(?:\.\d+)?)(?:\s*(?:ккал|kcal))?/u
  ]);
  const protein = findVal([
    /(?:белки?|белок|protein)[^0-9\n]{0,18}?(\d+(?:\.\d+)?)/u
  ]);
  const fat = findVal([
    /(?:жиры?|жир|total\s*fat|fat)[^0-9\n]{0,18}?(\d+(?:\.\d+)?)/u
  ]);
  const carbs = findVal([
    /(?:углеводы?|углевод|total\s*carbohydrate|carbohydrates?|carbs?)[^0-9\n]{0,18}?(\d+(?:\.\d+)?)/u
  ]);
  const fiber = findVal([
    /(?:пищевые\s+волокна|клетчатка|dietary\s*fiber|fiber)[^0-9\n]{0,18}?(\d+(?:\.\d+)?)/u
  ]);
  const servingGrams = findVal([
    /(?:serving\s*size|порция|масса\s+нетто)[^\n]{0,36}?\(?\s*(\d+(?:\.\d+)?)\s*(?:g|г)\b/u,
    /(?:порция|масса\s+нетто)[^0-9\n]{0,18}?(\d+(?:\.\d+)?)\s*(?:г|g)/u
  ]);

  const lines = txt.split('\n').map(s => s.trim()).filter(s => s.length >= 3 && !/^\d/.test(s) && !/nutrition\s+facts|пищевая\s+ценность|энергетическая|amount\s+per|sample\s+label/i.test(s));
  return {
    nameGuess: lines[0] ? lines[0].slice(0, 60) : '',
    kcal: kcal ?? 0,
    protein: protein ?? 0,
    fat: fat ?? 0,
    carbs: carbs ?? 0,
    fiber: fiber ?? 0,
    servingGrams: servingGrams || 100,
    isUnreadable: kcal === null && protein === null && carbs === null
  };
}
