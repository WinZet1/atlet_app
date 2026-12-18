// IndexedDB storage for on-device ONNX neural networks & privacy-preserving personal meal embeddings.
import { uid } from './engines.js';

const DB_NAME = 'atlet_vision_db_v1';
const DB_VERSION = 1;
const STORE_MODELS = 'models';
const STORE_MEMORY = 'personalMemory';

let dbPromise = null;

function openVisionDB() {
  if (dbPromise) return dbPromise;
  dbPromise = new Promise((resolve, reject) => {
    const req = indexedDB.open(DB_NAME, DB_VERSION);
    req.onupgradeneeded = () => {
      const db = req.result;
      if (!db.objectStoreNames.contains(STORE_MODELS)) {
        db.createObjectStore(STORE_MODELS, { keyPath: 'key' });
      }
      if (!db.objectStoreNames.contains(STORE_MEMORY)) {
        db.createObjectStore(STORE_MEMORY, { keyPath: 'id' });
      }
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error || new Error('IndexedDB недоступна'));
  });
  return dbPromise;
}

export async function getCachedModel(key) {
  try {
    const db = await openVisionDB();
    return await new Promise((resolve, reject) => {
      const tx = db.transaction(STORE_MODELS, 'readonly');
      const req = tx.objectStore(STORE_MODELS).get(key);
      req.onsuccess = () => resolve(req.result || null);
      req.onerror = () => reject(req.error);
    });
  } catch {
    return null;
  }
}

export async function putCachedModel(key, arrayBuffer, meta = {}) {
  const db = await openVisionDB();
  return new Promise((resolve, reject) => {
    const tx = db.transaction(STORE_MODELS, 'readwrite');
    tx.objectStore(STORE_MODELS).put({
      key,
      buffer: arrayBuffer,
      sizeBytes: arrayBuffer.byteLength,
      updatedAt: new Date().toISOString(),
      ...meta
    });
    tx.oncomplete = () => resolve(true);
    tx.onerror = () => reject(tx.error || new Error('Не удалось сохранить модель в кэш'));
  });
}

export async function getCachedModelStats() {
  try {
    const db = await openVisionDB();
    return await new Promise((resolve) => {
      const tx = db.transaction(STORE_MODELS, 'readonly');
      const store = tx.objectStore(STORE_MODELS);
      const details = [];
      let totalBytes = 0;
      const curReq = store.openCursor();
      curReq.onsuccess = () => {
        const cur = curReq.result;
        if (!cur) {
          resolve({
            totalBytes,
            totalMB: Number((totalBytes / (1024 * 1024)).toFixed(1)),
            keys: details.map(d => d.key),
            details
          });
          return;
        }
        const v = cur.value;
        const sz = Number(v.sizeBytes) || (v.buffer ? v.buffer.byteLength : 0);
        totalBytes += sz;
        details.push({ key: v.key, sizeBytes: sz, updatedAt: v.updatedAt });
        cur.continue();
      };
      curReq.onerror = () => resolve({ totalBytes: 0, totalMB: 0, keys: [], details: [] });
    });
  } catch {
    return { totalBytes: 0, totalMB: 0, keys: [], details: [] };
  }
}

export async function clearModelCache() {
  try {
    const db = await openVisionDB();
    await new Promise((resolve, reject) => {
      const tx = db.transaction(STORE_MODELS, 'readwrite');
      tx.objectStore(STORE_MODELS).clear();
      tx.oncomplete = () => resolve();
      tx.onerror = () => reject(tx.error);
    });
    return true;
  } catch {
    return false;
  }
}

/**
 * Downloads an ONNX binary via streaming Response reader, reports progress, and caches in IndexedDB.
 */
export async function downloadAndCacheModel(key, url, onProgress = null, expectedMinBytes = 100000) {
  const existing = await getCachedModel(key);
  if (existing && existing.buffer && existing.buffer.byteLength >= expectedMinBytes) {
    if (onProgress) onProgress({ key, loaded: existing.sizeBytes, total: existing.sizeBytes, pct: 100, cached: true });
    return existing.buffer;
  }

  const res = await fetch(url);
  if (!res.ok) {
    throw new Error(`Не удалось загрузить модель ${key} (HTTP ${res.status})`);
  }

  const total = Number(res.headers.get('Content-Length') || 0);
  let arrayBuffer;

  if (res.body && typeof res.body.getReader === 'function') {
    const reader = res.body.getReader();
    const chunks = [];
    let loaded = 0;
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      chunks.push(value);
      loaded += value.byteLength;
      if (onProgress) {
        const pct = total > 0 ? Math.min(99, Math.round((loaded / total) * 100)) : 50;
        onProgress({ key, loaded, total: total || loaded, pct, cached: false });
      }
    }
    const merged = new Uint8Array(loaded);
    let offset = 0;
    for (const chunk of chunks) {
      merged.set(chunk, offset);
      offset += chunk.byteLength;
    }
    arrayBuffer = merged.buffer;
  } else {
    arrayBuffer = await res.arrayBuffer();
  }

  if (!arrayBuffer || arrayBuffer.byteLength < expectedMinBytes) {
    throw new Error(`Модель ${key} повреждена или загружена не полностью`);
  }

  await putCachedModel(key, arrayBuffer, { url });
  if (onProgress) onProgress({ key, loaded: arrayBuffer.byteLength, total: arrayBuffer.byteLength, pct: 100, cached: false });
  return arrayBuffer;
}

function dotAndNorm(a, b) {
  if (!a || !b || a.length !== b.length) return -1;
  let dot = 0;
  let na = 0;
  let nb = 0;
  for (let i = 0; i < a.length; i += 1) {
    dot += a[i] * b[i];
    na += a[i] * a[i];
    nb += b[i] * b[i];
  }
  const denom = Math.sqrt(na) * Math.sqrt(nb);
  return denom > 1e-8 ? dot / denom : -1;
}

function normalizeVec(vec) {
  let s = 0;
  for (let i = 0; i < vec.length; i += 1) s += vec[i] * vec[i];
  const inv = 1 / Math.max(Math.sqrt(s), 1e-8);
  const out = new Float32Array(vec.length);
  for (let i = 0; i < vec.length; i += 1) out[i] = vec[i] * inv;
  return out;
}

export async function getAllPersonalMeals() {
  try {
    const db = await openVisionDB();
    return await new Promise((resolve) => {
      const tx = db.transaction(STORE_MEMORY, 'readonly');
      const req = tx.objectStore(STORE_MEMORY).getAll();
      req.onsuccess = () => resolve(Array.isArray(req.result) ? req.result : []);
      req.onerror = () => resolve([]);
    });
  } catch {
    return [];
  }
}

export async function getPersonalMemoryCount() {
  try {
    const db = await openVisionDB();
    return await new Promise((resolve) => {
      const tx = db.transaction(STORE_MEMORY, 'readonly');
      const req = tx.objectStore(STORE_MEMORY).count();
      req.onsuccess = () => resolve(Number(req.result) || 0);
      req.onerror = () => resolve(0);
    });
  } catch {
    return 0;
  }
}

export async function deletePersonalMeal(id) {
  try {
    const db = await openVisionDB();
    await new Promise((resolve, reject) => {
      const tx = db.transaction(STORE_MEMORY, 'readwrite');
      tx.objectStore(STORE_MEMORY).delete(id);
      tx.oncomplete = () => resolve();
      tx.onerror = () => reject(tx.error);
    });
    return true;
  } catch {
    return false;
  }
}

export async function clearPersonalMemory() {
  try {
    const db = await openVisionDB();
    await new Promise((resolve, reject) => {
      const tx = db.transaction(STORE_MEMORY, 'readwrite');
      tx.objectStore(STORE_MEMORY).clear();
      tx.oncomplete = () => resolve();
      tx.onerror = () => reject(tx.error);
    });
    return true;
  } catch {
    return false;
  }
}

/**
 * Self-learning embedding memory with anti-poisoning guards:
 * - Requires sharpness >= 4 (rejects severely blurry images)
 * - Requires realistic totalGrams & at least 1 ingredient
 * - Strengthens existing entry via L2 running mean if same dish & cosine >= 0.91
 */
export async function saveConfirmedMealEmbedding({
  embedding,
  dim,
  dishName,
  ingredients = [],
  segments = [],
  cookingMethod = 'unknown',
  totalGrams = 300,
  sharpness = 20,
  thumbnailDataUrl = '',
  customRecipeId = null,
  userNote = ''
}) {
  if (!embedding || !embedding.length || !dishName) return { saved: false, reason: 'no_embedding' };
  if (sharpness < 4) return { saved: false, reason: 'low_sharpness' };
  if (!ingredients.length || totalGrams < 15 || totalGrams > 4000) return { saved: false, reason: 'invalid_meal' };

  const cleanVec = normalizeVec(embedding);
  const existing = await getAllPersonalMeals();

  let match = null;
  let bestSim = -1;
  for (const item of existing) {
    if (item.dim !== cleanVec.length) continue;
    if (String(item.dishName).toLowerCase() !== String(dishName).toLowerCase()) continue;
    const sim = dotAndNorm(cleanVec, item.embedding);
    if (sim > bestSim) {
      bestSim = sim;
      match = item;
    }
  }

  const db = await openVisionDB();
  let record;
  if (match && bestSim >= 0.91) {
    const cnt = Math.min(20, (match.confirmCount || 1) + 1);
    const blended = new Float32Array(cleanVec.length);
    const wOld = (cnt - 1) / cnt;
    const wNew = 1 / cnt;
    for (let i = 0; i < cleanVec.length; i += 1) {
      blended[i] = match.embedding[i] * wOld + cleanVec[i] * wNew;
    }
    record = {
      ...match,
      embedding: normalizeVec(blended),
      ingredients: ingredients.map(x => ({
        nameRu: x.nameRu,
        canonicalName: x.canonicalName,
        matchedFoodId: x.matchedFoodId,
        cookingState: x.cookingState,
        relativeShare: x.relativeShare,
        grams: x.grams
      })),
      segments: (segments || []).map(s => ({
        id: s.id,
        idx: s.idx,
        color: s.color,
        classId: s.classId,
        nameRu: s.nameRu,
        bbox: s.bbox,
        center: s.center,
        polygon: s.polygon,
        areaRatio: s.areaRatio,
        grams: s.grams,
        confidence: s.confidence
      })),
      cookingMethod,
      totalGrams,
      thumbnailDataUrl: thumbnailDataUrl || match.thumbnailDataUrl || '',
      customRecipeId: customRecipeId || match.customRecipeId || null,
      userNote: userNote || match.userNote || '',
      confirmCount: cnt,
      updatedAt: new Date().toISOString()
    };
  } else {
    // Keep personal memory bounded to 150 meals (evict oldest single-confirm if full)
    if (existing.length >= 150) {
      const sorted = existing.slice().sort((a, b) => (a.confirmCount - b.confirmCount) || String(a.updatedAt).localeCompare(String(b.updatedAt)));
      if (sorted[0]) {
        await new Promise((res) => {
          const txDel = db.transaction(STORE_MEMORY, 'readwrite');
          txDel.objectStore(STORE_MEMORY).delete(sorted[0].id);
          txDel.oncomplete = () => res();
          txDel.onerror = () => res();
        });
      }
    }
    record = {
      id: uid('pmem'),
      dim: cleanVec.length,
      embedding: cleanVec,
      dishName: String(dishName).trim(),
      cookingMethod,
      totalGrams,
      thumbnailDataUrl: thumbnailDataUrl || '',
      customRecipeId: customRecipeId || null,
      userNote: userNote || '',
      confirmCount: 1,
      ingredients: ingredients.map(x => ({
        nameRu: x.nameRu,
        canonicalName: x.canonicalName,
        matchedFoodId: x.matchedFoodId,
        cookingState: x.cookingState,
        relativeShare: x.relativeShare,
        grams: x.grams
      })),
      segments: (segments || []).map(s => ({
        id: s.id,
        idx: s.idx,
        color: s.color,
        classId: s.classId,
        nameRu: s.nameRu,
        bbox: s.bbox,
        center: s.center,
        polygon: s.polygon,
        areaRatio: s.areaRatio,
        grams: s.grams,
        confidence: s.confidence
      })),
      createdAt: new Date().toISOString(),
      updatedAt: new Date().toISOString()
    };
  }

  await new Promise((resolve, reject) => {
    const tx = db.transaction(STORE_MEMORY, 'readwrite');
    tx.objectStore(STORE_MEMORY).put(record);
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error);
  });
  return { saved: true, id: record.id, confirmCount: record.confirmCount };
}

export async function findSimilarPersonalMeals(embedding, topK = 3) {
  if (!embedding || !embedding.length) return [];
  const all = await getAllPersonalMeals();
  const clean = normalizeVec(embedding);
  const scored = [];
  for (const item of all) {
    if (item.dim !== clean.length || !item.embedding) continue;
    const sim = dotAndNorm(clean, item.embedding);
    if (sim >= 0.78) {
      const reliability = Math.min(1.0, 0.75 + 0.08 * Math.min(4, item.confirmCount || 1));
      scored.push({ ...item, similarity: sim, boostedScore: sim * reliability });
    }
  }
  scored.sort((a, b) => b.boostedScore - a.boostedScore);
  return scored.slice(0, topK);
}
