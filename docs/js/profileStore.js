// Multi-profile registry, triple-redundant local persistence (localStorage + IndexedDB + CacheStorage vault),
// schema & version upgrade snapshots, offline compressed Transfer Codes, and optional Cloud Sync.

import { APP_VERSION, SCHEMA_VERSION } from './constants.js';

export const LEGACY_STORAGE_KEY = 'atlet_pwa_state_v1';
export const REGISTRY_KEY = 'atlet_accounts_registry_v2';
export const PROFILE_DATA_PREFIX = 'atlet_profile_data_v2_';

const PROFILES_DB_NAME = 'atlet_profiles_db_v1';
const STORE_META = 'meta';
const STORE_STATES = 'states';
const STORE_SNAPSHOTS = 'snapshots';

const USER_VAULT_CACHE = 'atlet-user-vault-v1';
const VAULT_REQUEST_URL = './__atlet_user_vault__.json';

let dbPromise = null;
let lastPersistenceGranted = false;

export const AVATAR_COLORS = [
  '#FF4528',
  '#3B82F6',
  '#10B981',
  '#F59E0B',
  '#8B5CF6',
  '#EC4899'
];

// MARK: - Utilities

function newId(prefix) {
  return `${prefix}_${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 6)}`;
}

const CYR_MAP = {
  а: 'a', б: 'b', в: 'v', г: 'g', д: 'd', е: 'e', ё: 'e', ж: 'zh', з: 'z',
  и: 'i', й: 'y', к: 'k', л: 'l', м: 'm', н: 'n', о: 'o', п: 'p', р: 'r',
  с: 's', т: 't', у: 'u', ф: 'f', х: 'h', ц: 'ts', ч: 'ch', ш: 'sh', щ: 'sch',
  ъ: '', ы: 'y', ь: '', э: 'e', ю: 'yu', я: 'ya'
};

export function normalizeUsername(raw) {
  const src = String(raw || '').trim().toLowerCase();
  let tr = '';
  for (const ch of src) {
    tr += CYR_MAP[ch] !== undefined ? CYR_MAP[ch] : ch;
  }
  const clean = tr.replace(/[^a-z0-9_.-]+/g, '_').replace(/^[_.-]+|[_.-]+$/g, '').slice(0, 24);
  return clean || 'atlet';
}

function uint8ToBase64Url(bytes) {
  let bin = '';
  const chunkSize = 8192;
  for (let i = 0; i < bytes.length; i += chunkSize) {
    const slice = bytes.subarray(i, Math.min(i + chunkSize, bytes.length));
    for (let j = 0; j < slice.length; j += 1) {
      bin += String.fromCharCode(slice[j]);
    }
  }
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/g, '');
}

function base64UrlToUint8(str) {
  let b64 = String(str || '').replace(/-/g, '+').replace(/_/g, '/');
  while (b64.length % 4) b64 += '=';
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i += 1) {
    out[i] = bin.charCodeAt(i);
  }
  return out;
}

function fnv1aHex(bytes) {
  let h = 0x811c9dc5;
  for (let i = 0; i < bytes.length; i += 1) {
    h ^= bytes[i];
    h = Math.imul(h, 0x01000193) >>> 0;
  }
  return h.toString(16).padStart(8, '0');
}

// Compact pure-JS SHA-256 fallback (for non-HTTPS LAN URLs where crypto.subtle may be absent)
function sha256FallbackHex(bytes) {
  const K = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
  ];
  const H = [
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
  ];
  const rotr = (n, x) => (x >>> n) | (x << (32 - n));
  const bitLen = bytes.length * 8;
  const padLen = ((bytes.length + 9 + 63) >> 6) << 6;
  const buf = new Uint8Array(padLen);
  buf.set(bytes);
  buf[bytes.length] = 0x80;
  const dv = new DataView(buf.buffer);
  dv.setUint32(padLen - 4, bitLen >>> 0, false);
  dv.setUint32(padLen - 8, Math.floor(bitLen / 0x100000000) >>> 0, false);

  const w = new Uint32Array(64);
  for (let off = 0; off < padLen; off += 64) {
    for (let i = 0; i < 16; i += 1) w[i] = dv.getUint32(off + i * 4, false);
    for (let i = 16; i < 64; i += 1) {
      const s0 = rotr(7, w[i - 15]) ^ rotr(18, w[i - 15]) ^ (w[i - 15] >>> 3);
      const s1 = rotr(17, w[i - 2]) ^ rotr(19, w[i - 2]) ^ (w[i - 2] >>> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) >>> 0;
    }
    let [a, b, c, d, e, f, g, h] = H;
    for (let i = 0; i < 64; i += 1) {
      const S1 = rotr(6, e) ^ rotr(11, e) ^ rotr(25, e);
      const ch = (e & f) ^ ((~e) & g);
      const t1 = (h + S1 + ch + K[i] + w[i]) >>> 0;
      const S0 = rotr(2, a) ^ rotr(13, a) ^ rotr(22, a);
      const maj = (a & b) ^ (a & c) ^ (b & c);
      const t2 = (S0 + maj) >>> 0;
      h = g; g = f; f = e; e = (d + t1) >>> 0;
      d = c; c = b; b = a; a = (t1 + t2) >>> 0;
    }
    H[0] = (H[0] + a) >>> 0; H[1] = (H[1] + b) >>> 0;
    H[2] = (H[2] + c) >>> 0; H[3] = (H[3] + d) >>> 0;
    H[4] = (H[4] + e) >>> 0; H[5] = (H[5] + f) >>> 0;
    H[6] = (H[6] + g) >>> 0; H[7] = (H[7] + h) >>> 0;
  }
  return H.map((x) => x.toString(16).padStart(8, '0')).join('');
}

export async function hashSecret(text) {
  const bytes = new TextEncoder().encode(String(text || ''));
  if (typeof crypto !== 'undefined' && crypto.subtle && typeof crypto.subtle.digest === 'function') {
    try {
      const digest = await crypto.subtle.digest('SHA-256', bytes);
      return Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, '0')).join('');
    } catch {
      // Fallback below
    }
  }
  return sha256FallbackHex(bytes);
}

export async function hashPin(profileId, pin) {
  const clean = String(pin || '').trim();
  if (!clean) return '';
  return hashSecret(`atlet_pin_v1:${profileId}:${clean}`);
}

export async function computeSyncKey(username, syncPassword) {
  const u = normalizeUsername(username);
  const pw = String(syncPassword || '');
  return hashSecret(`atlet_sync_v1:${u}:${pw}`);
}

// MARK: - IndexedDB Layer

function openProfilesDB() {
  if (typeof indexedDB === 'undefined') return Promise.reject(new Error('IndexedDB unavailable'));
  if (dbPromise) return dbPromise;
  dbPromise = new Promise((resolve, reject) => {
    const req = indexedDB.open(PROFILES_DB_NAME, 1);
    req.onupgradeneeded = (e) => {
      const db = e.target.result;
      if (!db.objectStoreNames.contains(STORE_META)) {
        db.createObjectStore(STORE_META, { keyPath: 'key' });
      }
      if (!db.objectStoreNames.contains(STORE_STATES)) {
        db.createObjectStore(STORE_STATES, { keyPath: 'profileId' });
      }
      if (!db.objectStoreNames.contains(STORE_SNAPSHOTS)) {
        const snapStore = db.createObjectStore(STORE_SNAPSHOTS, { keyPath: 'id' });
        snapStore.createIndex('by_profile', 'profileId', { unique: false });
      }
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => {
      dbPromise = null;
      reject(req.error);
    };
  });
  return dbPromise;
}

async function idbGet(storeName, key) {
  const db = await openProfilesDB();
  return new Promise((resolve) => {
    const tx = db.transaction(storeName, 'readonly');
    const req = tx.objectStore(storeName).get(key);
    req.onsuccess = () => resolve(req.result || null);
    req.onerror = () => resolve(null);
  });
}

async function idbPut(storeName, value) {
  const db = await openProfilesDB();
  return new Promise((resolve) => {
    const tx = db.transaction(storeName, 'readwrite');
    tx.objectStore(storeName).put(value);
    tx.oncomplete = () => resolve(true);
    tx.onerror = () => resolve(false);
  });
}

async function idbDelete(storeName, key) {
  const db = await openProfilesDB();
  return new Promise((resolve) => {
    const tx = db.transaction(storeName, 'readwrite');
    tx.objectStore(storeName).delete(key);
    tx.oncomplete = () => resolve(true);
    tx.onerror = () => resolve(false);
  });
}

// MARK: - State Migration & Registry Helpers

export function migrateUserState(rawState, defaultStateFn) {
  const base = defaultStateFn();
  if (!rawState || typeof rawState !== 'object') return base;

  const prof = rawState.profile && typeof rawState.profile === 'object' ? rawState.profile : {};
  const set = rawState.settings && typeof rawState.settings === 'object' ? rawState.settings : {};

  const merged = {
    ...base,
    ...rawState,
    schemaVersion: SCHEMA_VERSION,
    profile: {
      ...base.profile,
      ...prof,
      username: prof.username ? normalizeUsername(prof.username) : normalizeUsername(prof.name || 'atlet'),
      avatarColor: prof.avatarColor || base.profile.avatarColor || '#FF4528',
      createdAt: prof.createdAt || rawState.exportedAt || new Date().toISOString()
    },
    settings: {
      ...base.settings,
      ...set,
      lastAppVersion: APP_VERSION
    }
  };

  // Ensure array & map invariants remain intact across future schema bumps
  const arrayKeys = [
    'customExercises', 'favoriteExerciseIds', 'customPrograms', 'sessions',
    'personalRecords', 'customFoods', 'favoriteFoodIds', 'cachedRemoteFoods',
    'nutritionEntries', 'favoriteRecipeIds', 'customRecipes', 'savedRecognizedDishes',
    'savedMealPlans', 'shoppingList', 'fridgeItems', 'excludedIngredients',
    'recentCookedRecipes', 'bodyMeasurements', 'aiMessages'
  ];
  for (const k of arrayKeys) {
    if (!Array.isArray(merged[k])) merged[k] = base[k];
  }
  if (!merged.cycleWeeksByProgram || typeof merged.cycleWeeksByProgram !== 'object') merged.cycleWeeksByProgram = {};
  if (!merged.waterByDay || typeof merged.waterByDay !== 'object') merged.waterByDay = {};
  return merged;
}

function defaultRegistry() {
  return {
    schemaVersion: SCHEMA_VERSION,
    activeProfileId: 'prof_default_1',
    lastAppVersion: APP_VERSION,
    accounts: []
  };
}

function makeAccountMeta(profileId, state, overrides = {}) {
  const p = state.profile || {};
  const nowIso = new Date().toISOString();
  return {
    id: profileId,
    username: overrides.username ? normalizeUsername(overrides.username) : normalizeUsername(p.username || p.name || 'atlet'),
    displayName: String(overrides.displayName || p.name || 'Атлет').trim() || 'Атлет',
    avatarColor: overrides.avatarColor || p.avatarColor || '#FF4528',
    pinHash: overrides.pinHash !== undefined ? overrides.pinHash : '',
    createdAt: overrides.createdAt || p.createdAt || nowIso,
    updatedAt: nowIso,
    sessionsCount: Array.isArray(state.sessions) ? state.sessions.length : 0,
    diaryCount: Array.isArray(state.nutritionEntries) ? state.nutritionEntries.length : 0,
    lastCloudSyncAt: state.settings?.lastCloudSyncAt || overrides.lastCloudSyncAt || null
  };
}

function readRegistryRawSync() {
  try {
    const raw = localStorage.getItem(REGISTRY_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw);
    if (parsed && typeof parsed === 'object' && Array.isArray(parsed.accounts)) {
      return parsed;
    }
  } catch {}
  return null;
}

function readStateRawSync(storageKey) {
  try {
    const raw = localStorage.getItem(storageKey);
    return raw ? JSON.parse(raw) : null;
  } catch {
    return null;
  }
}

export function loadOrMigrateRegistrySync(defaultStateFn) {
  let reg = readRegistryRawSync();
  if (reg) {
    const activeId = reg.activeProfileId || reg.accounts[0]?.id || 'prof_default_1';
    reg.activeProfileId = activeId;
    const profRaw = readStateRawSync(PROFILE_DATA_PREFIX + activeId) || readStateRawSync(LEGACY_STORAGE_KEY);
    const state = migrateUserState(profRaw, defaultStateFn);
    return { registry: reg, activeProfileId: activeId, state };
  }

  // First boot on v2 schema: migrate existing v1 localStorage automatically if present
  reg = defaultRegistry();
  const legacy = readStateRawSync(LEGACY_STORAGE_KEY);
  const hasLegacyData = Boolean(
    legacy &&
    (legacy.profile?.hasCompletedOnboarding || (legacy.sessions?.length || 0) > 0 || (legacy.nutritionEntries?.length || 0) > 0)
  );

  if (hasLegacyData) {
    const migratedId = 'prof_migrated_1';
    const migratedState = migrateUserState(legacy, defaultStateFn);
    reg.activeProfileId = migratedId;
    reg.accounts = [makeAccountMeta(migratedId, migratedState)];
    try {
      localStorage.setItem(PROFILE_DATA_PREFIX + migratedId, JSON.stringify(migratedState));
      localStorage.setItem(REGISTRY_KEY, JSON.stringify(reg));
    } catch {}
    return { registry: reg, activeProfileId: migratedId, state: migratedState };
  }

  return {
    registry: reg,
    activeProfileId: reg.activeProfileId,
    state: migrateUserState(null, defaultStateFn)
  };
}

function hasSubstantialData(st) {
  if (!st || typeof st !== 'object') return false;
  return Boolean(
    st.profile?.hasCompletedOnboarding ||
    (st.sessions?.length || 0) > 0 ||
    (st.nutritionEntries?.length || 0) > 0 ||
    (st.customPrograms?.length || 0) > 0
  );
}

// MARK: - Triple-Vault Write & Auto-Recovery

async function writeCacheVault(payload) {
  if (typeof caches === 'undefined') return false;
  try {
    const cache = await caches.open(USER_VAULT_CACHE);
    const resp = new Response(JSON.stringify(payload), {
      headers: { 'Content-Type': 'application/json;charset=utf-8' }
    });
    await cache.put(VAULT_REQUEST_URL, resp);
    return true;
  } catch {
    return false;
  }
}

async function readCacheVault() {
  if (typeof caches === 'undefined') return null;
  try {
    const cache = await caches.open(USER_VAULT_CACHE);
    const match = await cache.match(VAULT_REQUEST_URL);
    if (!match) return null;
    return await match.json();
  } catch {
    return null;
  }
}

export function saveActiveProfileSyncAndVault(state, { pinHashOverride, skipAsyncMirror = false } = {}) {
  let reg = readRegistryRawSync() || defaultRegistry();
  const activeId = reg.activeProfileId || 'prof_default_1';
  reg.activeProfileId = activeId;
  reg.lastAppVersion = APP_VERSION;

  const cleanState = state;
  cleanState.schemaVersion = SCHEMA_VERSION;
  if (!cleanState.settings) cleanState.settings = {};
  cleanState.settings.lastAppVersion = APP_VERSION;

  const idx = reg.accounts.findIndex((a) => a.id === activeId);
  if (cleanState.profile?.hasCompletedOnboarding || idx >= 0) {
    const existing = idx >= 0 ? reg.accounts[idx] : {};
    const meta = makeAccountMeta(activeId, cleanState, {
      username: cleanState.profile?.username || existing.username,
      displayName: cleanState.profile?.name || existing.displayName,
      avatarColor: cleanState.profile?.avatarColor || existing.avatarColor,
      pinHash: pinHashOverride !== undefined ? pinHashOverride : (existing.pinHash || ''),
      createdAt: existing.createdAt
    });
    if (idx >= 0) reg.accounts[idx] = meta;
    else reg.accounts.unshift(meta);
  }

  const serialized = JSON.stringify(cleanState);
  try {
    localStorage.setItem(PROFILE_DATA_PREFIX + activeId, serialized);
    localStorage.setItem(REGISTRY_KEY, JSON.stringify(reg));
    localStorage.setItem(LEGACY_STORAGE_KEY, serialized);
  } catch (err) {
    console.warn('Не удалось записать профиль в localStorage:', err);
  }

  if (!skipAsyncMirror && cleanState.profile?.hasCompletedOnboarding) {
    const nowIso = new Date().toISOString();
    idbPut(STORE_META, { key: 'registry', value: reg, updatedAt: nowIso }).catch(() => {});
    idbPut(STORE_STATES, { profileId: activeId, state: cleanState, updatedAt: nowIso }).catch(() => {});
    writeCacheVault({ registry: reg, activeProfileId: activeId, state: cleanState, updatedAt: nowIso }).catch(() => {});
  }
  return reg;
}

async function pruneOldSnapshots(profileId, keepCount = 5) {
  try {
    const db = await openProfilesDB();
    const list = await new Promise((resolve) => {
      const tx = db.transaction(STORE_SNAPSHOTS, 'readonly');
      const idx = tx.objectStore(STORE_SNAPSHOTS).index('by_profile');
      const req = idx.getAll(profileId);
      req.onsuccess = () => resolve(Array.isArray(req.result) ? req.result : []);
      req.onerror = () => resolve([]);
    });
    if (list.length <= keepCount) return;
    list.sort((a, b) => String(b.createdAt).localeCompare(String(a.createdAt)));
    const toDrop = list.slice(keepCount);
    for (const s of toDrop) {
      await idbDelete(STORE_SNAPSHOTS, s.id);
    }
  } catch {}
}

export async function createSnapshot(profileId, state, reason = 'manual') {
  if (!state || !state.profile?.hasCompletedOnboarding) return null;
  const snap = {
    id: newId('snap'),
    profileId,
    createdAt: new Date().toISOString(),
    appVersion: APP_VERSION,
    reason,
    sessionsCount: Array.isArray(state.sessions) ? state.sessions.length : 0,
    diaryCount: Array.isArray(state.nutritionEntries) ? state.nutritionEntries.length : 0,
    state: JSON.parse(JSON.stringify(state))
  };
  await idbPut(STORE_SNAPSHOTS, snap);
  await pruneOldSnapshots(profileId, 5);
  return snap;
}

export async function listSnapshots(profileId) {
  try {
    const db = await openProfilesDB();
    const list = await new Promise((resolve) => {
      const tx = db.transaction(STORE_SNAPSHOTS, 'readonly');
      const idx = tx.objectStore(STORE_SNAPSHOTS).index('by_profile');
      const req = idx.getAll(profileId);
      req.onsuccess = () => resolve(Array.isArray(req.result) ? req.result : []);
      req.onerror = () => resolve([]);
    });
    return list
      .sort((a, b) => String(b.createdAt).localeCompare(String(a.createdAt)))
      .slice(0, 5)
      .map((s) => ({
        id: s.id,
        profileId: s.profileId,
        createdAt: s.createdAt,
        appVersion: s.appVersion,
        reason: s.reason,
        sessionsCount: s.sessionsCount || 0,
        diaryCount: s.diaryCount || 0
      }));
  } catch {
    return [];
  }
}

export async function restoreSnapshot(snapshotId, defaultStateFn) {
  const snap = await idbGet(STORE_SNAPSHOTS, snapshotId);
  if (!snap || !snap.state) {
    throw new Error('Снимок резервной копии не найден.');
  }
  const restored = migrateUserState(snap.state, defaultStateFn);
  const reg = readRegistryRawSync() || defaultRegistry();
  reg.activeProfileId = snap.profileId || reg.activeProfileId;
  try {
    localStorage.setItem(REGISTRY_KEY, JSON.stringify(reg));
  } catch {}
  saveActiveProfileSyncAndVault(restored);
  return restored;
}

export async function hydrateAndRecoverActiveProfile(currentSyncState, defaultStateFn) {
  let persistenceGranted = false;
  if (typeof navigator !== 'undefined' && navigator.storage && typeof navigator.storage.persist === 'function') {
    try {
      const already = await navigator.storage.persisted?.();
      persistenceGranted = already || (await navigator.storage.persist());
    } catch {}
  }
  lastPersistenceGranted = persistenceGranted;

  let reg = readRegistryRawSync();
  let restored = false;
  let source = null;
  let finalState = currentSyncState;

  // Recover automatically if localStorage was wiped by OS/browser update while IndexedDB or Cache Vault survived
  if (!hasSubstantialData(currentSyncState)) {
    const idbRegRow = await idbGet(STORE_META, 'registry').catch(() => null);
    const idbReg = idbRegRow?.value;
    if (idbReg && idbReg.activeProfileId) {
      const idbStateRow = await idbGet(STORE_STATES, idbReg.activeProfileId).catch(() => null);
      if (idbStateRow?.state && hasSubstantialData(idbStateRow.state)) {
        reg = idbReg;
        finalState = migrateUserState(idbStateRow.state, defaultStateFn);
        restored = true;
        source = 'indexeddb';
      }
    }
    if (!restored) {
      const vault = await readCacheVault();
      if (vault?.state && hasSubstantialData(vault.state)) {
        reg = vault.registry || defaultRegistry();
        reg.activeProfileId = vault.activeProfileId || reg.activeProfileId;
        finalState = migrateUserState(vault.state, defaultStateFn);
        restored = true;
        source = 'cache_vault';
      }
    }
    if (restored && reg) {
      try {
        localStorage.setItem(REGISTRY_KEY, JSON.stringify(reg));
      } catch {}
      saveActiveProfileSyncAndVault(finalState);
    }
  } else if (finalState.profile?.hasCompletedOnboarding) {
    // Ensure IndexedDB & CacheStorage Vault mirror is freshly populated even after upgrades
    const prevReg = reg || defaultRegistry();
    const versionChanged = prevReg.lastAppVersion && prevReg.lastAppVersion !== APP_VERSION;
    const activeId = prevReg.activeProfileId || 'prof_default_1';
    saveActiveProfileSyncAndVault(finalState);

    if (versionChanged) {
      await createSnapshot(activeId, finalState, 'app_update').catch(() => {});
    } else {
      const snaps = await listSnapshots(activeId);
      const todayPrefix = new Date().toISOString().slice(0, 10);
      if (!snaps.some((s) => String(s.createdAt).startsWith(todayPrefix))) {
        await createSnapshot(activeId, finalState, 'auto_daily').catch(() => {});
      }
    }
  }

  return { restored, source, state: finalState, persistenceGranted };
}

// MARK: - Multi-Profile Account Management

export function listProfiles() {
  const reg = readRegistryRawSync();
  if (!reg || !Array.isArray(reg.accounts)) return { activeProfileId: null, accounts: [] };
  const accounts = reg.accounts.slice().sort((a, b) => String(b.updatedAt).localeCompare(String(a.updatedAt)));
  return { activeProfileId: reg.activeProfileId, accounts };
}

export async function createProfileAccount({ displayName, username, pin, avatarColor, initialState, defaultStateFn }) {
  const reg = readRegistryRawSync() || defaultRegistry();
  const profileId = newId('prof');
  const cleanName = String(displayName || initialState?.profile?.name || 'Атлет').trim() || 'Атлет';
  const cleanUser = normalizeUsername(username || cleanName);
  const color = avatarColor || initialState?.profile?.avatarColor || '#FF4528';
  const pinHash = await hashPin(profileId, pin);

  const nextState = migrateUserState(initialState, defaultStateFn);
  nextState.profile.name = cleanName;
  nextState.profile.username = cleanUser;
  nextState.profile.avatarColor = color;
  nextState.profile.createdAt = new Date().toISOString();

  const account = makeAccountMeta(profileId, nextState, {
    username: cleanUser,
    displayName: cleanName,
    avatarColor: color,
    pinHash
  });
  reg.activeProfileId = profileId;
  reg.accounts = reg.accounts.filter((a) => a.id !== profileId);
  reg.accounts.unshift(account);
  reg.lastAppVersion = APP_VERSION;

  try {
    localStorage.setItem(REGISTRY_KEY, JSON.stringify(reg));
  } catch {}
  saveActiveProfileSyncAndVault(nextState, { pinHashOverride: pinHash });
  await createSnapshot(profileId, nextState, 'created').catch(() => {});
  return { account, state: nextState };
}

export async function switchProfileAccount(profileId, pinInput, defaultStateFn) {
  let reg = readRegistryRawSync();
  if (!reg) {
    const idbRegRow = await idbGet(STORE_META, 'registry').catch(() => null);
    reg = idbRegRow?.value || defaultRegistry();
  }
  const account = (reg.accounts || []).find((a) => a.id === profileId);
  if (!account) throw new Error('Профиль не найден на этом устройстве.');

  if (account.pinHash) {
    const enteredHash = await hashPin(profileId, pinInput);
    if (!pinInput || enteredHash !== account.pinHash) {
      throw new Error('Неверный PIN-код для этого профиля.');
    }
  }

  let rawState = readStateRawSync(PROFILE_DATA_PREFIX + profileId);
  if (!rawState) {
    const row = await idbGet(STORE_STATES, profileId).catch(() => null);
    rawState = row?.state || null;
  }
  if (!rawState) {
    throw new Error('Данные профиля отсутствуют локально. Восстановите по коду или резервной копии.');
  }

  const nextState = migrateUserState(rawState, defaultStateFn);
  reg.activeProfileId = profileId;
  try {
    localStorage.setItem(REGISTRY_KEY, JSON.stringify(reg));
  } catch {}
  saveActiveProfileSyncAndVault(nextState);
  return { account, state: nextState };
}

export async function updateActiveProfileAuth({ state, username, avatarColor, newPin, clearPin }) {
  const reg = readRegistryRawSync() || defaultRegistry();
  const activeId = reg.activeProfileId || 'prof_default_1';
  if (username) state.profile.username = normalizeUsername(username);
  if (avatarColor) state.profile.avatarColor = avatarColor;

  let pinHashOverride;
  if (clearPin) {
    pinHashOverride = '';
  } else if (newPin && String(newPin).trim().length >= 4) {
    pinHashOverride = await hashPin(activeId, newPin);
  }
  return saveActiveProfileSyncAndVault(state, { pinHashOverride });
}

export async function deleteProfileAccount(profileId) {
  const reg = readRegistryRawSync();
  if (!reg) return false;
  if (reg.activeProfileId === profileId) {
    throw new Error('Нельзя удалить активный профиль. Сначала переключитесь на другой.');
  }
  reg.accounts = (reg.accounts || []).filter((a) => a.id !== profileId);
  try {
    localStorage.setItem(REGISTRY_KEY, JSON.stringify(reg));
    localStorage.removeItem(PROFILE_DATA_PREFIX + profileId);
  } catch {}
  await idbDelete(STORE_STATES, profileId).catch(() => {});
  await idbPut(STORE_META, { key: 'registry', value: reg, updatedAt: new Date().toISOString() }).catch(() => {});
  return true;
}

export async function eraseAllProfilesData(defaultStateFn) {
  const reg = readRegistryRawSync();
  if (reg && Array.isArray(reg.accounts)) {
    for (const a of reg.accounts) {
      try { localStorage.removeItem(PROFILE_DATA_PREFIX + a.id); } catch {}
    }
  }
  try {
    localStorage.removeItem(REGISTRY_KEY);
    localStorage.removeItem(LEGACY_STORAGE_KEY);
  } catch {}
  if (typeof caches !== 'undefined') {
    await caches.delete(USER_VAULT_CACHE).catch(() => {});
  }
  try {
    const db = await openProfilesDB();
    await new Promise((resolve) => {
      const tx = db.transaction([STORE_META, STORE_STATES, STORE_SNAPSHOTS], 'readwrite');
      tx.objectStore(STORE_META).clear();
      tx.objectStore(STORE_STATES).clear();
      tx.objectStore(STORE_SNAPSHOTS).clear();
      tx.oncomplete = () => resolve();
      tx.onerror = () => resolve();
    });
  } catch {}
  return migrateUserState(null, defaultStateFn);
}

// MARK: - Portable Offline Transfer Code (ATLET1G: / ATLET1J:)

function trimStateForCode(state) {
  const copy = JSON.parse(JSON.stringify(state));
  if (Array.isArray(copy.cachedRemoteFoods) && copy.cachedRemoteFoods.length > 25) {
    copy.cachedRemoteFoods = copy.cachedRemoteFoods.slice(0, 25);
  }
  if (Array.isArray(copy.aiMessages) && copy.aiMessages.length > 15) {
    copy.aiMessages = copy.aiMessages.slice(-15);
  }
  return copy;
}

export async function encodeProfileTransferCode(state) {
  const payload = {
    v: 2,
    appVersion: APP_VERSION,
    exportedAt: new Date().toISOString(),
    state: trimStateForCode(state)
  };
  const jsonBytes = new TextEncoder().encode(JSON.stringify(payload));
  const checksum = fnv1aHex(jsonBytes);

  if (typeof CompressionStream === 'function') {
    try {
      const cs = new CompressionStream('gzip');
      const writer = cs.writable.getWriter();
      writer.write(jsonBytes);
      writer.close();
      const compressedBuf = await new Response(cs.readable).arrayBuffer();
      const b64 = uint8ToBase64Url(new Uint8Array(compressedBuf));
      return `ATLET1G:${checksum}:${b64}`;
    } catch {}
  }
  return `ATLET1J:${checksum}:${uint8ToBase64Url(jsonBytes)}`;
}

export async function decodeProfileTransferCode(codeStr, defaultStateFn) {
  const clean = String(codeStr || '').replace(/\s+/g, '').trim();
  const parts = clean.split(':');
  if (parts.length !== 3 || (parts[0] !== 'ATLET1G' && parts[0] !== 'ATLET1J')) {
    throw new Error('Некорректный формат кода профиля. Код должен начинаться с ATLET1G: или ATLET1J:');
  }
  const [prefix, expectedCsum, b64] = parts;
  let jsonBytes;
  try {
    const rawBytes = base64UrlToUint8(b64);
    if (prefix === 'ATLET1G') {
      if (typeof DecompressionStream !== 'function') {
        throw new Error('Ваш браузер не поддерживает распаковку GZIP-кода. Воспользуйтесь файлом .json.');
      }
      const ds = new DecompressionStream('gzip');
      const writer = ds.writable.getWriter();
      writer.write(rawBytes);
      writer.close();
      const decompressedBuf = await new Response(ds.readable).arrayBuffer();
      jsonBytes = new Uint8Array(decompressedBuf);
    } else {
      jsonBytes = rawBytes;
    }
  } catch (err) {
    throw new Error(err?.message || 'Код повреждён или скопирован не полностью.');
  }

  const actualCsum = fnv1aHex(jsonBytes);
  if (actualCsum !== expectedCsum) {
    throw new Error('Контрольная сумма кода не совпала — вероятно, часть кода потерялась при копировании.');
  }

  const decoded = JSON.parse(new TextDecoder().decode(jsonBytes));
  const rawState = decoded?.state || decoded;
  if (!rawState || typeof rawState !== 'object' || !rawState.profile) {
    throw new Error('Внутри кода не найдены данные профиля.');
  }
  const restored = migrateUserState(rawState, defaultStateFn);
  restored.profile.hasCompletedOnboarding = true;
  return restored;
}

// MARK: - Optional Cloud Profile Sync

export async function pushProfileToCloud({ state, username, syncPassword, serverUrl, token }) {
  const base = String(serverUrl || state.settings?.syncBackendURL || state.settings?.aiBackendURL || '').trim().replace(/\/+$/, '');
  if (!base) throw new Error('Укажите URL сервера синхронизации.');
  if (!username || !syncPassword || syncPassword.length < 4) {
    throw new Error('Укажите логин и пароль синхронизации (минимум 4 символа).');
  }
  const syncKey = await computeSyncKey(username, syncPassword);
  const cleanPayload = trimStateForCode(state);
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;

  const res = await fetch(`${base}/api/profile/sync`, {
    method: 'POST',
    headers,
    body: JSON.stringify({
      consentGranted: true,
      syncKey,
      username: normalizeUsername(username),
      displayName: state.profile?.name || 'Атлет',
      updatedAt: new Date().toISOString(),
      appVersion: APP_VERSION,
      payload: cleanPayload
    })
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(data.error || `Ошибка сервера (HTTP ${res.status})`);
  return data;
}

export async function pullProfileFromCloud({ username, syncPassword, serverUrl, token, defaultStateFn }) {
  const base = String(serverUrl || '').trim().replace(/\/+$/, '');
  if (!base) throw new Error('Укажите URL сервера синхронизации.');
  if (!username || !syncPassword || syncPassword.length < 4) {
    throw new Error('Укажите логин и пароль синхронизации.');
  }
  const syncKey = await computeSyncKey(username, syncPassword);
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;

  const res = await fetch(`${base}/api/profile/pull`, {
    method: 'POST',
    headers,
    body: JSON.stringify({
      consentGranted: true,
      syncKey,
      username: normalizeUsername(username)
    })
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(data.error || `Ошибка загрузки (HTTP ${res.status})`);
  if (!data?.payload?.profile) throw new Error('Ответ сервера не содержит данных профиля.');
  const restored = migrateUserState(data.payload, defaultStateFn);
  restored.profile.hasCompletedOnboarding = true;
  return { state: restored, savedAt: data.savedAt || data.updatedAt || null };
}

// MARK: - Protection Health Status

export async function getProtectionStatus() {
  const reg = readRegistryRawSync();
  const activeId = reg?.activeProfileId || 'prof_default_1';
  const hasLocalStorage = Boolean(reg && localStorage.getItem(PROFILE_DATA_PREFIX + activeId));
  let hasIndexedDB = false;
  let snapshotsCount = 0;
  try {
    const row = await idbGet(STORE_STATES, activeId);
    hasIndexedDB = Boolean(row?.state);
    const snaps = await listSnapshots(activeId);
    snapshotsCount = snaps.length;
  } catch {}
  let hasVaultCache = false;
  try {
    const vault = await readCacheVault();
    hasVaultCache = Boolean(vault?.state);
  } catch {}

  return {
    persistenceGranted: lastPersistenceGranted,
    hasLocalStorage,
    hasIndexedDB,
    hasVaultCache,
    snapshotsCount,
    accountsCount: reg?.accounts?.length || 0,
    appVersion: APP_VERSION
  };
}
