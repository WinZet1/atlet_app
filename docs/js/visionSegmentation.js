// Multi-stage image quality assessment, white-balance normalization,
// CIE-Lab perceptual plate & food region segmentation with radial SVG polygons,
// and physics-based mass distribution (area * height * shape * density).

export async function dataUrlToCanvas(dataUrl, maxSide = 768) {
  const img = await new Promise((resolve, reject) => {
    const im = new Image();
    im.onload = () => resolve(im);
    im.onerror = () => reject(new Error('Не удалось декодировать изображение'));
    im.src = dataUrl;
  });
  const w0 = img.naturalWidth || img.width || 1;
  const h0 = img.naturalHeight || img.height || 1;
  const scale = Math.min(1, maxSide / Math.max(w0, h0));
  const w = Math.max(16, Math.round(w0 * scale));
  const h = Math.max(16, Math.round(h0 * scale));
  const canvas = document.createElement('canvas');
  canvas.width = w;
  canvas.height = h;
  canvas.getContext('2d').drawImage(img, 0, 0, w, h);
  return canvas;
}

/**
 * Stage 1A: Image Quality Check (Laplacian sharpness, luminance exposure & glare).
 */
export function assessImageQuality(canvas) {
  const sw = 128;
  const sh = 128;
  const probe = document.createElement('canvas');
  probe.width = sw;
  probe.height = sh;
  probe.getContext('2d').drawImage(canvas, 0, 0, sw, sh);
  const { data } = probe.getContext('2d').getImageData(0, 0, sw, sh);

  const luma = new Float32Array(sw * sh);
  let sumL = 0;
  let overCnt = 0;
  let sumR = 0;
  let sumG = 0;
  let sumB = 0;

  for (let i = 0, p = 0; i < data.length; i += 4, p += 1) {
    const r = data[i];
    const g = data[i + 1];
    const b = data[i + 2];
    sumR += r;
    sumG += g;
    sumB += b;
    const y = 0.299 * r + 0.587 * g + 0.114 * b;
    luma[p] = y;
    sumL += y;
    if (y > 246) overCnt += 1;
  }

  const n = sw * sh;
  const meanLuma = sumL / n;
  const glareRatio = overCnt / n;

  // Center-region Laplacian variance
  let lapSum = 0;
  let lapSq = 0;
  let cnt = 0;
  for (let y = 16; y < sh - 16; y += 1) {
    for (let x = 16; x < sw - 16; x += 1) {
      const c = y * sw + x;
      const lap = 4 * luma[c] - luma[c - 1] - luma[c + 1] - luma[c - sw] - luma[c + sw];
      lapSum += lap;
      lapSq += lap * lap;
      cnt += 1;
    }
  }
  const lapMean = lapSum / Math.max(cnt, 1);
  const lapVar = Math.max(0, lapSq / Math.max(cnt, 1) - lapMean * lapMean);
  const sharpness = Math.sqrt(lapVar);

  const isBlurry = sharpness < 7.5;
  const isDark = meanLuma < 52;
  const isOverexposed = glareRatio > 0.32;

  return {
    sharpness: Number(sharpness.toFixed(1)),
    meanLuma: Math.round(meanLuma),
    glareRatio: Number(glareRatio.toFixed(2)),
    isBlurry,
    isDark,
    isOverexposed,
    avgRgb: [sumR / n, sumG / n, sumB / n],
    qualityLabel: isBlurry
      ? 'Смазано / низкая резкость'
      : isDark
      ? 'Слабое освещение (выполнена автокоррекция)'
      : isOverexposed
      ? 'Сильные блики'
      : 'Хорошее качество'
  };
}

/**
 * Stage 1B: Mild White-Balance & Exposure Normalization for poor lighting.
 */
export function normalizeFoodCanvas(srcCanvas, quality) {
  const w = srcCanvas.width;
  const h = srcCanvas.height;
  const out = document.createElement('canvas');
  out.width = w;
  out.height = h;
  const ctx = out.getContext('2d');
  ctx.drawImage(srcCanvas, 0, 0);

  if (!quality) return out;
  const imgData = ctx.getImageData(0, 0, w, h);
  const d = imgData.data;

  // Gray-world gentle WB + brightness lift when dark
  const [mr, mg, mb] = quality.avgRgb || [128, 128, 128];
  const avgAll = (mr + mg + mb) / 3 || 128;
  const gainR = Math.min(1.22, Math.max(0.84, 1 + (avgAll / Math.max(mr, 20) - 1) * 0.45));
  const gainG = Math.min(1.22, Math.max(0.84, 1 + (avgAll / Math.max(mg, 20) - 1) * 0.45));
  const gainB = Math.min(1.22, Math.max(0.84, 1 + (avgAll / Math.max(mb, 20) - 1) * 0.45));
  const lumaLift = quality.meanLuma < 82 ? Math.min(1.38, 102 / Math.max(quality.meanLuma, 35)) : 1.0;

  for (let i = 0; i < d.length; i += 4) {
    d[i] = Math.min(255, Math.max(0, d[i] * gainR * lumaLift));
    d[i + 1] = Math.min(255, Math.max(0, d[i + 1] * gainG * lumaLift));
    d[i + 2] = Math.min(255, Math.max(0, d[i + 2] * gainB * lumaLift));
  }

  // Adaptive gamma + mild p1..p99 luminance contrast stretch under dim lighting
  if (quality.meanLuma < 92) {
    const gamma = quality.meanLuma < 65 ? 0.72 : 0.85;
    let lo = 255;
    let hi = 0;
    for (let i = 0; i < d.length; i += 4) {
      for (let c = 0; c < 3; c += 1) {
        const v = 255 * Math.pow(d[i + c] / 255, gamma);
        d[i + c] = v;
        if (v < lo) lo = v;
        if (v > hi) hi = v;
      }
    }
    const span = hi - lo;
    if (span > 24) {
      const scale = 255 / span;
      for (let i = 0; i < d.length; i += 4) {
        d[i] = Math.min(255, Math.max(0, (d[i] - lo) * scale));
        d[i + 1] = Math.min(255, Math.max(0, (d[i + 1] - lo) * scale));
        d[i + 2] = Math.min(255, Math.max(0, (d[i + 2] - lo) * scale));
      }
    }
  }
  ctx.putImageData(imgData, 0, 0);
  return out;
}

/**
 * Produces a center-focused crop canvas for Multi-Crop TTA or Stage-4 re-analysis.
 */
export function makeCenterFocusCanvas(srcCanvas, cropRatio = 0.78) {
  const sw = srcCanvas.width;
  const sh = srcCanvas.height;
  const cw = Math.max(24, Math.round(sw * cropRatio));
  const ch = Math.max(24, Math.round(sh * cropRatio));
  const sx = Math.max(0, Math.floor((sw - cw) / 2));
  const sy = Math.max(0, Math.floor((sh - ch) / 2));
  const out = document.createElement('canvas');
  out.width = cw;
  out.height = ch;
  out.getContext('2d').drawImage(srcCanvas, sx, sy, cw, ch, 0, 0, cw, ch);
  return out;
}

/**
 * Traces a smooth organic contour polygon around a clustered pixel set using
 * radial bins from the cluster centroid (normalized 0..1000 for SVG overlay).
 */
function buildRadialPolygon(xsNorm, ysNorm, numBins = 16) {
  if (!xsNorm.length) return [[200, 200], [800, 200], [800, 800], [200, 800]];
  let cx = 0;
  let cy = 0;
  for (let i = 0; i < xsNorm.length; i += 1) {
    cx += xsNorm[i];
    cy += ysNorm[i];
  }
  cx /= xsNorm.length;
  cy /= ysNorm.length;

  const bins = new Float32Array(numBins);
  const counts = new Uint16Array(numBins);
  // Keep 90th percentile radius per angular bin for smooth non-spiky contour
  const binLists = Array.from({ length: numBins }, () => []);
  for (let i = 0; i < xsNorm.length; i += 1) {
    const dx = xsNorm[i] - cx;
    const dy = ysNorm[i] - cy;
    let ang = Math.atan2(dy, dx);
    if (ang < 0) ang += Math.PI * 2;
    const b = Math.min(numBins - 1, Math.floor((ang / (Math.PI * 2)) * numBins));
    binLists[b].push(Math.hypot(dx, dy));
    counts[b] += 1;
  }

  let meanR = 0;
  let nonEmpty = 0;
  for (let b = 0; b < numBins; b += 1) {
    if (binLists[b].length) {
      binLists[b].sort((a, c) => a - c);
      const idx90 = Math.min(binLists[b].length - 1, Math.floor(binLists[b].length * 0.90));
      bins[b] = binLists[b][idx90];
      meanR += bins[b];
      nonEmpty += 1;
    }
  }
  meanR = nonEmpty > 0 ? meanR / nonEmpty : 0.14;
  for (let b = 0; b < numBins; b += 1) {
    if (!binLists[b].length) bins[b] = meanR * 0.72;
  }

  // Gentle circular 3-tap smoothing so contour hugs plate items smoothly
  const pts = [];
  for (let b = 0; b < numBins; b += 1) {
    const prev = bins[(b - 1 + numBins) % numBins];
    const next = bins[(b + 1) % numBins];
    const rSmooth = 0.25 * prev + 0.50 * bins[b] + 0.25 * next;
    const ang = ((b + 0.5) / numBins) * Math.PI * 2;
    const px = Math.min(985, Math.max(15, Math.round((cx + Math.cos(ang) * rSmooth * 1.04) * 1000)));
    const py = Math.min(985, Math.max(15, Math.round((cy + Math.sin(ang) * rSmooth * 1.04) * 1000)));
    pts.push([px, py]);
  }
  return pts;
}

function makeCropCanvas(srcCanvas, bbox) {
  const [x0, y0, x1, y1] = bbox;
  const sw = srcCanvas.width;
  const sh = srcCanvas.height;
  const sx = Math.max(0, Math.floor(x0 * sw));
  const sy = Math.max(0, Math.floor(y0 * sh));
  const cw = Math.max(24, Math.min(sw - sx, Math.ceil((x1 - x0) * sw)));
  const ch = Math.max(24, Math.min(sh - sy, Math.ceil((y1 - y0) * sh)));
  const out = document.createElement('canvas');
  out.width = cw;
  out.height = ch;
  out.getContext('2d').drawImage(srcCanvas, sx, sy, cw, ch, 0, 0, cw, ch);
  return out;
}

/**
 * Stage 2: Plate Boundary & Perceptual Food Region Segmentation.
 * Combines optional detector boxes with spatially coherent CIE opponent-color K-means
 * and determines whether the image is a homogeneous single dish or multi-item plate.
 */
export function detectPlateAndSegmentRegions(srcCanvas, { detectorBoxes = [], maxRegions = 5 } = {}) {
  const w = 96;
  const h = 96;
  const probe = document.createElement('canvas');
  probe.width = w;
  probe.height = h;
  probe.getContext('2d').drawImage(srcCanvas, 0, 0, w, h);
  const { data } = probe.getContext('2d').getImageData(0, 0, w, h);

  // Foreground mask inside central plate oval (or union of detector boxes if strong food/bowl boxes found)
  const useBoxes = detectorBoxes.filter(b => b.score >= 0.35);
  const rimR = [];
  const rimG = [];
  const rimB = [];

  for (let y = 0; y < h; y += 1) {
    const ny = (y / h - 0.5) * 2;
    for (let x = 0; x < w; x += 1) {
      const nx = (x / w - 0.5) * 2;
      const r2 = nx * nx + ny * ny;
      if (r2 > 0.72 && r2 <= 0.94) {
        const idx = (y * w + x) * 4;
        rimR.push(data[idx] / 255);
        rimG.push(data[idx + 1] / 255);
        rimB.push(data[idx + 2] / 255);
      }
    }
  }
  const meanRimR = rimR.length ? rimR.reduce((a, b) => a + b, 0) / rimR.length : 0.85;
  const meanRimG = rimG.length ? rimG.reduce((a, b) => a + b, 0) / rimG.length : 0.85;
  const meanRimB = rimB.length ? rimB.reduce((a, b) => a + b, 0) / rimB.length : 0.85;

  const pts = [];
  for (let y = 0; y < h; y += 1) {
    const ny = (y / h - 0.5) * 2;
    const yn = y / h;
    for (let x = 0; x < w; x += 1) {
      const nx = (x / w - 0.5) * 2;
      const xn = x / w;
      const r2 = nx * nx + ny * ny;
      if (r2 > 0.90) continue;

      if (useBoxes.length) {
        const insideAny = useBoxes.some(b => xn >= b.bbox[0] - 0.04 && xn <= b.bbox[2] + 0.04 && yn >= b.bbox[1] - 0.04 && yn <= b.bbox[3] + 0.04);
        if (!insideAny && r2 > 0.62) continue;
      }

      const idx = (y * w + x) * 4;
      const r = data[idx] / 255;
      const g = data[idx + 1] / 255;
      const b = data[idx + 2] / 255;
      const bgDist = Math.hypot(r - meanRimR, g - meanRimG, b - meanRimB);
      if (bgDist < 0.11 && r2 > 0.42) continue;

      const lum = 0.299 * r + 0.587 * g + 0.114 * b;
      const rg = r - g;
      const by = 0.5 * (r + g) - b;
      pts.push({
        x: xn,
        y: yn,
        lum,
        feats: [lum * 1.1, rg * 1.75, by * 1.75, xn * 1.35, yn * 1.35]
      });
    }
  }

  if (pts.length < 70) {
    const fallbackBox = [0.12, 0.12, 0.88, 0.88];
    return [
      {
        id: 'seg_0',
        bbox: fallbackBox,
        center: [500, 500],
        polygon: [[140, 140], [860, 140], [860, 860], [140, 860]],
        areaRatio: 1,
        estHeightFactor: 1.0,
        cropCanvas: makeCropCanvas(srcCanvas, fallbackBox)
      }
    ];
  }

  // Check chromatic variance across dish to avoid over-splitting a uniform single dish (e.g. soup or porridge)
  let meanRG = 0;
  let meanBY = 0;
  for (const p of pts) {
    meanRG += p.feats[1];
    meanBY += p.feats[2];
  }
  meanRG /= pts.length;
  meanBY /= pts.length;
  let colorVar = 0;
  for (const p of pts) {
    colorVar += (p.feats[1] - meanRG) ** 2 + (p.feats[2] - meanBY) ** 2;
  }
  colorVar /= pts.length;

  const kTarget = colorVar < 0.022 ? 2 : Math.min(maxRegions, 5);
  const sorted = pts.slice().sort((a, b) => (a.feats[3] * 1.2 + a.feats[4] * 0.7 + a.feats[1] * 0.5) - (b.feats[3] * 1.2 + b.feats[4] * 0.7 + b.feats[1] * 0.5));
  const centers = [];
  for (let i = 0; i < kTarget; i += 1) {
    const q = (i + 0.5) / kTarget;
    centers.push(sorted[Math.min(sorted.length - 1, Math.floor(sorted.length * q))].feats.slice());
  }

  const labels = new Int32Array(pts.length);
  for (let iter = 0; iter < 12; iter += 1) {
    for (let i = 0; i < pts.length; i += 1) {
      const f = pts[i].feats;
      let bestC = 0;
      let bestD = Infinity;
      for (let c = 0; c < kTarget; c += 1) {
        const cf = centers[c];
        const d =
          (f[0] - cf[0]) ** 2 +
          (f[1] - cf[1]) ** 2 +
          (f[2] - cf[2]) ** 2 +
          (f[3] - cf[3]) ** 2 +
          (f[4] - cf[4]) ** 2;
        if (d < bestD) {
          bestD = d;
          bestC = c;
        }
      }
      labels[i] = bestC;
    }

    const sums = Array.from({ length: kTarget }, () => [0, 0, 0, 0, 0]);
    const counts = new Int32Array(kTarget);
    for (let i = 0; i < pts.length; i += 1) {
      const c = labels[i];
      counts[c] += 1;
      for (let d = 0; d < 5; d += 1) sums[c][d] += pts[i].feats[d];
    }
    for (let c = 0; c < kTarget; c += 1) {
      if (counts[c] > 0) {
        for (let d = 0; d < 5; d += 1) centers[c][d] = sums[c][d] / counts[c];
      }
    }
  }

  const regions = [];
  for (let c = 0; c < kTarget; c += 1) {
    const cXs = [];
    const cYs = [];
    const cLums = [];
    for (let i = 0; i < pts.length; i += 1) {
      if (labels[i] === c) {
        cXs.push(pts[i].x);
        cYs.push(pts[i].y);
        cLums.push(pts[i].lum);
      }
    }
    if (cXs.length / pts.length < 0.06) continue;

    const sx = cXs.slice().sort((a, b) => a - b);
    const sy = cYs.slice().sort((a, b) => a - b);
    const x0 = Math.max(0.02, sx[Math.floor(sx.length * 0.03)] - 0.02);
    const x1 = Math.min(0.98, sx[Math.min(sx.length - 1, Math.floor(sx.length * 0.97))] + 0.02);
    const y0 = Math.max(0.02, sy[Math.floor(sy.length * 0.03)] - 0.02);
    const y1 = Math.min(0.98, sy[Math.min(sy.length - 1, Math.floor(sy.length * 0.97))] + 0.02);

    const mLum = cLums.reduce((a, b) => a + b, 0) / cLums.length;
    const lumVar = cLums.reduce((s, v) => s + (v - mLum) ** 2, 0) / cLums.length;
    const estHeight = Math.max(0.68, Math.min(1.55, 0.84 + Math.sqrt(lumVar) * 2.1));

    const cx = Math.round(((x0 + x1) * 0.5) * 1000);
    const cy = Math.round(((y0 + y1) * 0.5) * 1000);
    const bbox = [x0, y0, x1, y1];

    regions.push({
      id: `seg_${regions.length}`,
      bbox,
      center: [cx, cy],
      polygon: buildRadialPolygon(cXs, cYs, 16),
      areaRatio: Number((cXs.length / pts.length).toFixed(3)),
      estHeightFactor: Number(estHeight.toFixed(2)),
      cropCanvas: makeCropCanvas(srcCanvas, bbox)
    });
  }

  if (!regions.length) {
    const fallbackBox = [0.12, 0.12, 0.88, 0.88];
    return [
      {
        id: 'seg_0',
        bbox: fallbackBox,
        center: [500, 500],
        polygon: [[140, 140], [860, 140], [860, 860], [140, 860]],
        areaRatio: 1,
        estHeightFactor: 1.0,
        cropCanvas: makeCropCanvas(srcCanvas, fallbackBox)
      }
    ];
  }
  return regions;
}

/**
 * Optional Stage 5 enhancement: estimates relative vertical food mound height across
 * left / center / right horizontal bands from a second side-angle photograph.
 */
export function analyzeSideAngleProfile(sideCanvas) {
  if (!sideCanvas) return null;
  const w = 96;
  const h = 64;
  const probe = document.createElement('canvas');
  probe.width = w;
  probe.height = h;
  probe.getContext('2d').drawImage(sideCanvas, 0, 0, w, h);
  const { data } = probe.getContext('2d').getImageData(0, 0, w, h);

  // Sample background tone from top corners
  const bg = [];
  for (let x of [4, w - 5]) {
    const i = (4 * w + x) * 4;
    bg.push([data[i], data[i + 1], data[i + 2]]);
  }
  const bgR = (bg[0][0] + bg[1][0]) * 0.5;
  const bgG = (bg[0][1] + bg[1][1]) * 0.5;
  const bgB = (bg[0][2] + bg[1][2]) * 0.5;

  const bandHeights = [0, 0, 0];
  const bandCounts = [0, 0, 0];

  for (let x = 8; x < w - 8; x += 1) {
    let topFoodY = h;
    let botFoodY = 0;
    for (let y = 6; y < h - 6; y += 1) {
      const idx = (y * w + x) * 4;
      const d = Math.hypot(data[idx] - bgR, data[idx + 1] - bgG, data[idx + 2] - bgB);
      if (d > 38) {
        if (y < topFoodY) topFoodY = y;
        if (y > botFoodY) botFoodY = y;
      }
    }
    const span = Math.max(0, botFoodY - topFoodY) / h;
    const band = Math.min(2, Math.floor((x / w) * 3));
    bandHeights[band] += span;
    bandCounts[band] += 1;
  }

  const avgBands = bandHeights.map((s, i) => (bandCounts[i] ? s / bandCounts[i] : 0.25));
  const globalAvg = Math.max(0.08, (avgBands[0] + avgBands[1] + avgBands[2]) / 3);
  return {
    leftMult: Math.min(1.55, Math.max(0.68, avgBands[0] / globalAvg)),
    centerMult: Math.min(1.55, Math.max(0.68, avgBands[1] / globalAvg)),
    rightMult: Math.min(1.55, Math.max(0.68, avgBands[2] / globalAvg))
  };
}

export function analyzeMultiAngleProfiles(canvases = []) {
  const profiles = (canvases || []).map(analyzeSideAngleProfile).filter(Boolean);
  if (!profiles.length) return null;
  if (profiles.length === 1) return profiles[0];
  return {
    leftMult: profiles.reduce((s, p) => s + p.leftMult, 0) / profiles.length,
    centerMult: profiles.reduce((s, p) => s + p.centerMult, 0) / profiles.length,
    rightMult: profiles.reduce((s, p) => s + p.rightMult, 0) / profiles.length
  };
}

/**
 * Stage 5 Physics Mass Distributor (not area-only!):
 * weight_i ~ visualArea_i * typicalHeightCm_i * sideHeightMult_i * shapeFactor_i * densityGPerCm3_i
 * Reconciles integers with largest-remainder method so sum(grams) === totalGrams.
 */
export function distributeMassByPhysics(items = [], totalGrams = 300, sideProfile = null) {
  const list = items.map(x => ({ ...x }));
  const target = Math.max(1, Math.round(Number(totalGrams) || 0));
  if (!list.length) return list;

  const rawScores = list.map((item) => {
    const area = Math.max(0.04, Number(item.areaRatio) || (Number(item.relativeShare) || 0.25));
    const heightCm = Math.max(0.4, Number(item.typicalHeightCm) || 2.2);
    const shape = Math.max(0.35, Number(item.shapeFactor) || 0.75);
    const density = Math.max(0.22, Number(item.densityGPerCm3) || 0.92);
    let sideMult = 1.0;
    if (sideProfile && item.center) {
      const cxNorm = item.center[0] / 1000;
      sideMult = cxNorm < 0.36 ? sideProfile.leftMult : cxNorm > 0.64 ? sideProfile.rightMult : sideProfile.centerMult;
    }
    const localRelief = Math.max(0.70, Math.min(1.45, Number(item.estHeightFactor) || 1.0));
    return area * heightCm * sideMult * localRelief * shape * density;
  });

  const sumScore = Math.max(1e-6, rawScores.reduce((a, b) => a + b, 0));
  const rawTargets = rawScores.map(s => (s / sumScore) * target);
  const floored = rawTargets.map(v => Math.floor(v));
  let rem = target - floored.reduce((a, b) => a + b, 0);
  const order = rawTargets.map((v, idx) => ({ idx, frac: v - floored[idx] })).sort((a, b) => b.frac - a.frac);
  for (let i = 0; i < order.length && rem > 0; i += 1) {
    floored[order[i].idx] += 1;
    rem -= 1;
  }

  return list.map((item, idx) => ({
    ...item,
    grams: floored[idx],
    relativeShare: Number((floored[idx] / target).toFixed(3))
  }));
}
