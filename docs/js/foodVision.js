// Food Vision, Two-Stage Verified Nutrition Resolver, Label OCR,
// Offline Russian Meal Parser, Pantry Matcher & Popular Foods Tracker.
import { uid } from './engines.js';

const isMinorProfile = (profile) => Number(profile?.age || 24) < 18;

const RU_STOP = new Set([
  'с', 'и', 'на', 'из', 'в', 'во', 'по', 'для', 'от', 'без', 'под', 'над',
  'или', 'до', 'при', 'грамм', 'грамма', 'граммов', 'гр', 'кг', 'мл', 'шт', 'порция', 'порции'
]);

const COOKING_STATE_MAP = {
  raw: 'сырой',
  cooked: 'приготовленный',
  boiled: 'варёный',
  steamed: 'на пару',
  grilled: 'на гриле',
  baked: 'запечённый',
  fried: 'жареный',
  ready: 'готовый',
  unknown: 'ориентир'
};

export const COOKING_METHOD_LABELS = {
  unknown: 'Авто (определит ИИ)',
  boiled: 'Варка / на пару',
  baked: 'Запекание в духовке',
  grilled: 'Гриль / сухая сковорода',
  fried: 'Жарка на масле',
  raw: 'Свежие / без термообработки',
  mixed: 'Смешанное / салат / соус'
};

const HIDDEN_EXTRAS_FOOD_HINTS = {
  butter_or_oil: {
    label: 'Растительное масло (при жарке / заправке)',
    canonicalName: 'Масло подсолнечное',
    defaultGrams: 10,
    cookingState: 'ready'
  },
  cream_sauce: {
    label: 'Сливочный соус / сливки / сметана',
    canonicalName: 'Сметана 15%',
    defaultGrams: 30,
    cookingState: 'ready'
  },
  mayo_dressing: {
    label: 'Заправка майонезная / соус',
    canonicalName: 'Майонез классический 67%',
    defaultGrams: 20,
    cookingState: 'ready'
  },
  sugar_syrup: {
    label: 'Сахар / сироп / мёд',
    canonicalName: 'Мёд натуральный',
    defaultGrams: 15,
    cookingState: 'ready'
  }
};

function normText(str) {
  return String(str || '')
    .toLowerCase()
    .replace(/ё/g, 'е')
    .replace(/[^\p{L}\p{N}\s%-]/gu, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

function tokenize(str) {
  return normText(str)
    .split(' ')
    .map(w => w.trim())
    .filter(w => w.length >= 2 && !RU_STOP.has(w));
}

function stemRu(word) {
  if (word.length <= 4) return word;
  return word.replace(/(ами|ями|ого|его|ому|ему|ыми|ими|ость|ая|яя|ое|ее|ые|ие|ов|ев|ей|ий|ый|ой|ам|ям|ах|ях|ом|ем|ую|юю|у|ю|а|я|о|е|и|ы)$/u, '') || word;
}

/**
 * Resizes an image file in-browser via Canvas, strips EXIF, and produces a
 * compact JPEG dataUrl + base64 payload suitable for fast mobile upload.
 */
export async function compressImageFile(file, { maxSide = 1024, quality = 0.82 } = {}) {
  if (!file) throw new Error('Файл изображения не выбран');
  const dataUrlRaw = await new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result || ''));
    reader.onerror = () => reject(new Error('Не удалось прочитать файл изображения'));
    reader.readAsDataURL(file);
  });

  const img = await new Promise((resolve, reject) => {
    const image = new Image();
    image.onload = () => resolve(image);
    image.onerror = () => reject(new Error('Неверный формат изображения'));
    image.src = dataUrlRaw;
  });

  const w = img.naturalWidth || img.width || 1;
  const h = img.naturalHeight || img.height || 1;
  const scale = Math.min(1, maxSide / Math.max(w, h));
  const outW = Math.max(1, Math.round(w * scale));
  const outH = Math.max(1, Math.round(h * scale));

  const canvas = document.createElement('canvas');
  canvas.width = outW;
  canvas.height = outH;
  const ctx = canvas.getContext('2d');
  ctx.drawImage(img, 0, 0, outW, outH);

  const dataUrl = canvas.toDataURL('image/jpeg', quality);
  const commaIdx = dataUrl.indexOf(',');
  const base64 = commaIdx >= 0 ? dataUrl.slice(commaIdx + 1) : dataUrl;
  return {
    dataUrl,
    base64,
    mimeType: 'image/jpeg',
    width: outW,
    height: outH
  };
}

/**
 * Matches AI-identified food items against verified local food database + user foods,
 * preferring matching raw/cooked state so calculations never confuse dry vs cooked weight.
 */
export const VerifiedNutritionResolver = {
  scoreMatch(item, food) {
    if (item.matchedFoodId && food.id === item.matchedFoodId) return 120;
    const qNames = [item.canonicalName, item.canonicalFoodIdHint, item.nameRu, item.searchQuery].filter(Boolean);
    const fName = normText(food.name);
    const fTokens = tokenize(food.name).map(stemRu);
    let bestScore = 0;

    for (const qRaw of qNames) {
      const q = normText(qRaw);
      if (!q) continue;
      if (fName === q || food.id === qRaw) return 100;
      if (fName.includes(q) || q.includes(fName)) {
        bestScore = Math.max(bestScore, 76);
      }
      const qTokens = tokenize(q).map(stemRu);
      if (qTokens.length) {
        let weightedHits = 0;
        let exactHits = 0;
        for (const qt of qTokens) {
          if (fTokens.some(ft => ft === qt)) {
            weightedHits += 1.0;
            exactHits += 1;
          } else if (fTokens.some(ft => (qt.length >= 5 && ft.startsWith(qt.slice(0, 5))) || (ft.length >= 5 && qt.startsWith(ft.slice(0, 5))))) {
            weightedHits += 0.65;
          } else if (fTokens.some(ft => (qt.length >= 4 && ft.startsWith(qt.slice(0, 4))) || (ft.length >= 4 && qt.startsWith(ft.slice(0, 4))))) {
            weightedHits += 0.35;
          }
        }
        const coverage = weightedHits / Math.max(qTokens.length, 1);
        const overlapScore = weightedHits * 20 + exactHits * 12 + coverage * 35;
        if (weightedHits > 0) bestScore = Math.max(bestScore, overlapScore);
      }
    }

    if (bestScore <= 0) return 0;

    // Bonus for raw/cooked state alignment
    const reqState = String(item.state || item.cookingState || 'cooked').toLowerCase();
    const foodState = String(food.state || 'ready').toLowerCase();
    const isReqCooked = ['cooked', 'boiled', 'steamed', 'grilled', 'baked', 'fried', 'ready'].includes(reqState);
    if (reqState === foodState) bestScore += 16;
    else if (isReqCooked && foodState === 'cooked') bestScore += 14;
    else if (isReqCooked && foodState === 'ready') bestScore += 8;
    else if (reqState === 'raw' && foodState === 'cooked') bestScore -= 18;
    else if (isReqCooked && foodState === 'raw') bestScore -= 12;

    if (food.verified || (food.nutritionSource && !food.isCustom)) bestScore += 4;
    return bestScore;
  },

  resolveIngredient(rawItem, allFoods = [], extraUSDAFoods = []) {
    const pool = [...(allFoods || []), ...(extraUSDAFoods || [])];
    const query = rawItem.canonicalName || rawItem.nameRu || rawItem.name || '';
    const scored = pool
      .map(food => ({ food, score: this.scoreMatch(rawItem, food) }))
      .filter(x => x.score >= 28)
      .sort((a, b) => b.score - a.score);

    const best = scored[0]?.food || null;
    const isEstimatedFallback = !best;
    const per100 = best
      ? {
          kcal: Number(best.kcalPer100g) || 0,
          protein: Number(best.proteinPer100g) || 0,
          fat: Number(best.fatPer100g) || 0,
          carbs: Number(best.carbsPer100g) || 0,
          fiber: Number(best.fiberPer100g) || 0
        }
      : {
          kcal: Math.max(0, Number(rawItem.fallbackKcalPer100g) || 120),
          protein: Math.max(0, Number(rawItem.fallbackProteinPer100g) || 6),
          fat: Math.max(0, Number(rawItem.fallbackFatPer100g) || 4),
          carbs: Math.max(0, Number(rawItem.fallbackCarbsPer100g) || 12),
          fiber: Math.max(0, Number(rawItem.fallbackFiberPer100g) || 1.5)
        };

    const cookingState = rawItem.state || rawItem.cookingState || best?.state || 'cooked';
    const rawShare = rawItem.estimatedSharePercent
      ? Number(rawItem.estimatedSharePercent) / 100
      : Number(rawItem.relativeShare);
    return {
      id: rawItem.id || uid('ving'),
      nameRu: rawItem.nameRu || best?.name || query || 'Продукт',
      canonicalName: query || rawItem.canonicalFoodIdHint || best?.name || rawItem.nameRu,
      matchedFoodId: best?.id || null,
      matchedFoodName: best?.name || null,
      nutritionSource: best?.nutritionSource || best?.source || (best?.isCustom ? 'Пользовательская база' : 'Приблизительная оценка (нет точного совпадения в БД)'),
      isVerifiedMatch: Boolean(best),
      isEstimatedFallback,
      cookingState,
      cookingStateLabel: COOKING_STATE_MAP[cookingState] || COOKING_STATE_MAP.unknown,
      yieldFactor: best?.yieldFactor || 1,
      relativeShare: Math.max(0.01, Number.isFinite(rawShare) && rawShare > 0 ? rawShare : 0.2),
      grams: Math.max(0, Math.round(Number(rawItem.grams) || 0)),
      confidence: Math.min(1, Math.max(0.15, Number(rawItem.confidence) || (best ? 0.78 : 0.45))),
      notes: rawItem.notes || '',
      per100
    };
  },

  resolveAll(items = [], totalGrams = 300, allFoods = [], extraUSDAFoods = []) {
    const resolved = (items || []).map(item => this.resolveIngredient(item, allFoods, extraUSDAFoods));
    return reconcileWeightsToTotal(resolved, totalGrams);
  }
};

/**
 * Guarantees exact reconciliation so sum(ingredient.grams) === totalGrams
 * while preserving user proportions when weights are nonzero or using relativeShare.
 */
export function reconcileWeightsToTotal(ingredients = [], totalGrams = 0) {
  const list = (ingredients || []).map(x => ({ ...x }));
  const target = Math.max(1, Math.round(Number(totalGrams) || 0));
  if (!list.length) return list;

  const existingSum = list.reduce((s, x) => s + Math.max(0, Number(x.grams) || 0), 0);
  const shareSum = list.reduce((s, x) => s + Math.max(0.001, Number(x.relativeShare) || 0.1), 0);

  let rawTargets;
  if (existingSum > 0 && list.every(x => Number(x.grams) >= 0) && list.some(x => Number(x.grams) > 0)) {
    rawTargets = list.map(x => ((Number(x.grams) || 0) / existingSum) * target);
  } else {
    rawTargets = list.map(x => (Math.max(0.001, Number(x.relativeShare) || 0.1) / shareSum) * target);
  }

  // Largest remainder method for exact integer sum
  const floored = rawTargets.map(v => Math.floor(v));
  let remainder = target - floored.reduce((a, b) => a + b, 0);
  const order = rawTargets
    .map((v, idx) => ({ idx, frac: v - floored[idx] }))
    .sort((a, b) => b.frac - a.frac);

  for (let i = 0; i < order.length && remainder > 0; i += 1) {
    floored[order[i].idx] += 1;
    remainder -= 1;
  }

  return list.map((item, idx) => ({
    ...item,
    grams: floored[idx],
    relativeShare: target > 0 ? Number((floored[idx] / target).toFixed(3)) : item.relativeShare
  }));
}

/**
 * Computes exact totals from verified DB ingredients + uncertainty band + source breakdown.
 */
export function calculateWithUncertainty(ingredients = [], { cookingMethod = 'unknown', confidence = 0.72, profile = null } = {}) {
  let kcal = 0;
  let protein = 0;
  let fat = 0;
  let carbs = 0;
  let fiber = 0;
  let totalGrams = 0;
  let verifiedGrams = 0;
  const sources = new Set();

  for (const ing of ingredients) {
    const g = Math.max(0, Number(ing.grams) || 0);
    const factor = g / 100;
    const p100 = ing.per100 || {};
    kcal += (Number(p100.kcal) || 0) * factor;
    protein += (Number(p100.protein) || 0) * factor;
    fat += (Number(p100.fat) || 0) * factor;
    carbs += (Number(p100.carbs) || 0) * factor;
    fiber += (Number(p100.fiber) || 0) * factor;
    totalGrams += g;
    if (ing.isVerifiedMatch) verifiedGrams += g;
    if (ing.nutritionSource) sources.add(ing.nutritionSource);
  }

  const verifiedRatio = totalGrams > 0 ? verifiedGrams / totalGrams : 0;
  const conf = Math.min(0.95, Math.max(0.25, Number(confidence) || 0.72));
  // Uncertainty widens for fried/mixed dishes, low AI confidence, or unverified ingredients
  let spread = 0.08 + (1 - conf) * 0.18 + (1 - verifiedRatio) * 0.14;
  if (cookingMethod === 'fried' || cookingMethod === 'mixed') spread += 0.06;
  spread = Math.min(0.35, Math.max(0.08, spread));

  const minorMode = profile ? isMinorProfile(profile) : false;
  return {
    totalGrams: Math.round(totalGrams),
    kcal: Math.round(kcal),
    kcalMin: Math.max(0, Math.round(kcal * (1 - spread))),
    kcalMax: Math.round(kcal * (1 + spread)),
    protein: Number(protein.toFixed(1)),
    fat: Number(fat.toFixed(1)),
    carbs: Number(carbs.toFixed(1)),
    fiber: Number(fiber.toFixed(1)),
    uncertaintyPct: Math.round(spread * 100),
    verifiedRatio: Number(verifiedRatio.toFixed(2)),
    sources: Array.from(sources),
    isMinorNeutralMode: minorMode
  };
}

export function buildExtraIngredientFromHint(hintKey, allFoods = []) {
  const hint = HIDDEN_EXTRAS_FOOD_HINTS[hintKey];
  if (!hint) return null;
  const resolved = VerifiedNutritionResolver.resolveIngredient(
    {
      nameRu: hint.label,
      canonicalName: hint.canonicalName,
      cookingState: hint.cookingState,
      grams: hint.defaultGrams,
      confidence: 0.9
    },
    allFoods
  );
  resolved.grams = hint.defaultGrams;
  return resolved;
}

/**
 * Offline Russian natural-language meal parser (works without internet / AI key).
 * Example: "куриная грудка 180г, гречка вареная 150г и масло 10г"
 */
export const LocalTextMealParser = {
  parse(text, allFoods = []) {
    const raw = String(text || '').trim();
    if (!raw) return { dishName: '', items: [] };

    const chunks = raw
      .split(/[,;\n]+|\s+и\s+/iu)
      .map(s => s.trim())
      .filter(Boolean);

    const items = [];
    for (const chunk of chunks) {
      let grams = 100;
      let clean = chunk;

      const gMatch = chunk.match(/(\d+(?:[.,]\d+)?)\s*(г|гр|грамм(?:а|ов)?|мл)(?=$|[\s.,;!?)])/iu);
      const kgMatch = chunk.match(/(\d+(?:[.,]\d+)?)\s*кг(?=$|[\s.,;!?)])/iu);
      const pcsMatch = chunk.match(/(\d+(?:[.,]\d+)?)\s*(шт|куск(?:а|ов)?|ложки?|ст\.?\s*л\.?|ч\.?\s*л\.?)(?=$|[\s.,;!?)])/iu);

      if (kgMatch) {
        grams = Math.round(parseFloat(kgMatch[1].replace(',', '.')) * 1000);
        clean = chunk.replace(kgMatch[0], '').trim();
      } else if (gMatch) {
        grams = Math.round(parseFloat(gMatch[1].replace(',', '.')));
        clean = chunk.replace(gMatch[0], '').trim();
      } else if (pcsMatch) {
        const count = parseFloat(pcsMatch[1].replace(',', '.'));
        const unit = pcsMatch[2].toLowerCase();
        const mult = unit.startsWith('ч') ? 5 : unit.startsWith('ст') || unit.startsWith('л') ? 15 : 65;
        grams = Math.round(count * mult);
        clean = chunk.replace(pcsMatch[0], '').trim();
      } else {
        const trailNum = chunk.match(/^(.+?)\s+(\d{2,4})$/u);
        if (trailNum) {
          clean = trailNum[1].trim();
          grams = Math.round(Number(trailNum[2]) || 100);
        }
      }

      if (!clean || grams <= 0) continue;

      let cookingState = 'cooked';
      const n = normText(clean);
      if (/(^|\s)сыр(ой|ая|ое|ые)(?=$|\s)/u.test(n) || /(^|\s)сух(ой|ая|ое)(?=$|\s)/u.test(n)) cookingState = 'raw';
      else if (/(^|\s)жарен/u.test(n)) cookingState = 'fried';
      else if (/(^|\s)запеч/u.test(n)) cookingState = 'baked';
      else if (/(^|\s)(вар[её]н|отвар)/u.test(n)) cookingState = 'boiled';
      else if (/(^|\s)свеж/u.test(n)) cookingState = 'ready';

      const resolved = VerifiedNutritionResolver.resolveIngredient(
        {
          nameRu: clean.charAt(0).toUpperCase() + clean.slice(1),
          canonicalName: clean,
          cookingState,
          grams,
          confidence: 0.82
        },
        allFoods
      );
      resolved.grams = grams;
      items.push(resolved);
    }

    const totalG = items.reduce((s, x) => s + (x.grams || 0), 0);
    const itemsWithShare = items.map(x => ({
      ...x,
      relativeShare: totalG > 0 ? Number((x.grams / totalG).toFixed(3)) : 1 / Math.max(items.length, 1)
    }));

    return {
      dishName: itemsWithShare.length === 1 ? itemsWithShare[0].nameRu : 'Блюдо из описания',
      totalGrams: totalG,
      items: itemsWithShare
    };
  }
};

/**
 * HTTP Client talking exclusively to user-configured server-side backend (never exposes API keys).
 */
export const FoodVisionClient = {
  _headers(settings) {
    const headers = { 'Content-Type': 'application/json' };
    if (settings?.aiToken) headers.Authorization = `Bearer ${settings.aiToken}`;
    return headers;
  },

  _baseUrl(settings) {
    return String(settings?.aiBackendURL || '').trim().replace(/\/+$/, '');
  },

  async checkHealth(settings) {
    const base = this._baseUrl(settings);
    if (!base) {
      return { configured: false, ok: false, error: 'URL серверного бэкенда ИИ не указан.' };
    }
    try {
      const controller = new AbortController();
      const t = setTimeout(() => controller.abort(), 7000);
      const res = await fetch(`${base}/api/health`, {
        method: 'GET',
        headers: settings?.aiToken ? { Authorization: `Bearer ${settings.aiToken}` } : undefined,
        signal: controller.signal
      });
      clearTimeout(t);
      const data = await res.json().catch(() => ({}));
      if (!res.ok) {
        return { configured: true, ok: false, status: res.status, error: data.error || `HTTP ${res.status}` };
      }
      return { configured: true, ok: true, ...data };
    } catch (e) {
      return { configured: true, ok: false, error: e?.name === 'AbortError' ? 'Таймаут подключения к серверу ИИ.' : 'Не удалось подключиться к серверу ИИ.' };
    }
  },

  async analyzePhoto({ base64, mimeType = 'image/jpeg', totalGrams, cookingMethodHint = 'unknown', notes = '', isMinor = false, localHypothesis = null }, settings) {
    const base = this._baseUrl(settings);
    if (!base) throw new Error('Серверный URL для анализа фото не настроен. Укажите его в Настройках.');
    if (!settings?.allowFoodPhotoAI) throw new Error('Включите согласие на отправку фотографий блюд в Настройках.');

    const controller = new AbortController();
    const t = setTimeout(() => controller.abort(), 28000);
    try {
      const res = await fetch(`${base}/api/food/analyze-photo`, {
        method: 'POST',
        headers: this._headers(settings),
        signal: controller.signal,
        body: JSON.stringify({
          imageBase64: base64,
          mimeType,
          totalGrams: Math.max(10, Math.round(Number(totalGrams) || 300)),
          cookingMethodHint,
          packagingHint: notes,
          localHypothesis,
          consentGranted: true,
          isMinor
        })
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) {
        throw new Error(data.error || `Ошибка сервера ИИ (${res.status})`);
      }
      return data;
    } catch (e) {
      if (e?.name === 'AbortError') throw new Error('Превышено время ожидания ответа нейросети. Проверьте интернет и повторите.');
      throw e;
    } finally {
      clearTimeout(t);
    }
  },

  async analyzeLabel({ base64, mimeType = 'image/jpeg' }, settings) {
    const base = this._baseUrl(settings);
    if (!base) throw new Error('Серверный URL ИИ не настроен. Вы можете заполнить данные с упаковки вручную.');
    if (!settings?.allowFoodPhotoAI) throw new Error('Разрешите отправку фото на сервер ИИ в Настройках.');

    const controller = new AbortController();
    const t = setTimeout(() => controller.abort(), 24000);
    try {
      const res = await fetch(`${base}/api/food/analyze-label`, {
        method: 'POST',
        headers: this._headers(settings),
        signal: controller.signal,
        body: JSON.stringify({
          imageBase64: base64,
          mimeType,
          consentGranted: true
        })
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) throw new Error(data.error || `Ошибка распознавания этикетки (${res.status})`);
      return data;
    } catch (e) {
      if (e?.name === 'AbortError') throw new Error('Таймаут распознавания этикетки.');
      throw e;
    } finally {
      clearTimeout(t);
    }
  },

  async analyzeText({ description }, settings) {
    const base = this._baseUrl(settings);
    if (!base) throw new Error('Backend не подключён');
    if (!settings?.allowFoodPhotoAI && !settings?.shareTrainingDataWithAI) {
      throw new Error('Требуется согласие на отправку запроса ИИ в Настройках.');
    }
    const controller = new AbortController();
    const t = setTimeout(() => controller.abort(), 16000);
    try {
      const res = await fetch(`${base}/api/food/analyze-text`, {
        method: 'POST',
        headers: this._headers(settings),
        signal: controller.signal,
        body: JSON.stringify({
          text: description,
          consentGranted: true
        })
      });
      const data = await res.json().catch(() => ({}));
      if (!res.ok) throw new Error(data.error || `Ошибка сервера (${res.status})`);
      return data;
    } finally {
      clearTimeout(t);
    }
  },

  async searchUSDA(query, settings) {
    const base = this._baseUrl(settings);
    if (!base || settings?.usdaEnabled === false) return [];
    try {
      const res = await fetch(`${base}/api/nutrition/usda-search?q=${encodeURIComponent(query)}`, {
        headers: settings?.aiToken ? { Authorization: `Bearer ${settings.aiToken}` } : undefined
      });
      if (!res.ok) return [];
      const data = await res.json().catch(() => ({}));
      return Array.isArray(data.foods) ? data.foods : [];
    } catch {
      return [];
    }
  }
};

/**
 * Matches available pantry ingredients entered by user against recipe library.
 */
export const PantryRecipeMatcher = {
  parsePantry(text) {
    return String(text || '')
      .split(/[,;\n]+/u)
      .map(s => tokenize(s).map(stemRu))
      .filter(tokens => tokens.length > 0);
  },

  matchRecipe(recipe, pantryTokenGroups, excludeGroups = []) {
    const ingredients = recipe.ingredients || [];
    if (!ingredients.length) return { matched: 0, total: 0, pct: 0, matchedNames: [], missingIngredients: [], excludedHit: false };

    if (excludeGroups.length) {
      for (const ing of ingredients) {
        const ingTokens = tokenize(ing.foodName || ing.name || '').map(stemRu);
        const exHit = excludeGroups.some(group =>
          group.every(et => ingTokens.some(it => it === et || (et.length >= 4 && it.startsWith(et.slice(0, 4)))))
        );
        if (exHit) {
          return { matched: 0, total: ingredients.length, pct: 0, matchedNames: [], missingIngredients: [], excludedHit: true };
        }
      }
    }

    if (!pantryTokenGroups.length) {
      return { matched: 0, total: ingredients.length, pct: 0, matchedNames: [], missingIngredients: ingredients.slice(), excludedHit: false };
    }

    const matchedNames = [];
    const missingIngredients = [];
    for (const ing of ingredients) {
      const ingName = ing.foodName || ing.name || '';
      const ingTokens = tokenize(ingName).map(stemRu);
      const hit = pantryTokenGroups.some(group =>
        group.every(pt => ingTokens.some(it => it === pt || (pt.length >= 4 && it.startsWith(pt.slice(0, 4)))))
      );
      if (hit) matchedNames.push(ingName);
      else missingIngredients.push(ing);
    }
    const total = ingredients.length;
    const matched = matchedNames.length;
    const pct = Math.round((matched / Math.max(total, 1)) * 100);
    return { matched, total, pct, matchedNames, missingIngredients, excludedHit: false };
  },

  sortAndAnnotate(recipes, pantryText, { excludedList = [], maxPrepMinutes = null, allergies = [] } = {}) {
    const groups = this.parsePantry(pantryText);
    const exGroups = (excludedList || []).map(x => tokenize(x).map(stemRu)).filter(g => g.length);
    const allergySet = new Set(allergies || []);

    const safePool = recipes.filter(r => {
      if (allergySet.size && (r.allergens || []).some(a => allergySet.has(a))) return false;
      if (maxPrepMinutes && Number(r.prepTimeMinutes) > maxPrepMinutes) return false;
      return true;
    });

    if (!groups.length && !exGroups.length) return safePool.map(r => ({ recipe: r, match: null }));
    return safePool
      .map(recipe => ({ recipe, match: this.matchRecipe(recipe, groups, exGroups) }))
      .filter(x => !x.match.excludedHit && (!groups.length || x.match.matched > 0))
      .sort((a, b) => {
        if (b.match.pct !== a.match.pct) return b.match.pct - a.match.pct;
        if (b.match.matched !== a.match.matched) return b.match.matched - a.match.matched;
        return (a.recipe.prepTimeMinutes || 30) - (b.recipe.prepTimeMinutes || 30);
      });
  }
};

/**
 * Extracts timer minutes from a Russian recipe step string (e.g., "18–20 минут", "5 мин").
 */
export function parseStepTimerMinutes(stepText) {
  const m = String(stepText || '').match(/(\d+(?:[.,]\d+)?)\s*(?:[–-]\s*(\d+(?:[.,]\d+)?))?\s*(?:минут[уы]?|мин\.?)\b/iu);
  if (!m) return null;
  const a = parseFloat(m[1].replace(',', '.'));
  const b = m[2] ? parseFloat(m[2].replace(',', '.')) : null;
  const mins = b ? Math.round((a + b) / 2) : Math.round(a);
  return Number.isFinite(mins) && mins >= 1 && mins <= 180 ? mins : null;
}

/**
 * Offline-first Intelligent Recipe Advisor (works completely without internet using 1066+ verified recipes + foods_ru.json).
 */
export const SmartRecipeAdvisor = {
  composeCustomRecipeFromFoods({ mentionedFoods = [], profile = null }) {
    if (!mentionedFoods.length) return null;
    const picked = mentionedFoods.slice(0, 5);
    const ingRows = picked.map((f, idx) => {
      const grams = f.category === 'nutsAndOils' ? 10 : idx === 0 ? 180 : 120;
      const fac = grams / 100;
      return {
        food: f,
        foodId: f.id,
        foodName: f.name,
        grams,
        kcal: (f.kcalPer100g || 0) * fac,
        protein: (f.proteinPer100g || 0) * fac,
        fat: (f.fatPer100g || 0) * fac,
        carbs: (f.carbsPer100g || 0) * fac,
        fiber: (f.fiberPer100g || 0) * fac
      };
    });
    const totW = Math.max(50, Math.round(ingRows.reduce((s, x) => s + x.grams, 0) * 0.94));
    const sumK = ingRows.reduce((s, x) => s + x.kcal, 0);
    const sumP = ingRows.reduce((s, x) => s + x.protein, 0);
    const sumF = ingRows.reduce((s, x) => s + x.fat, 0);
    const sumC = ingRows.reduce((s, x) => s + x.carbs, 0);
    const sumFib = ingRows.reduce((s, x) => s + x.fiber, 0);
    const per100 = 100 / totW;
    const allergens = Array.from(new Set(picked.flatMap(f => f.allergens || [])));
    const names = picked.map(f => f.name.split('(')[0].trim());

    return {
      id: uid('crec'),
      name: `Авторское блюдо: ${names.slice(0, 3).join(' + ')}`,
      description: `Сбалансированный рецепт из выбранных продуктов (${names.join(', ')}), рассчитанный по проверенной базе продуктов.`,
      categories: ['lunch', 'dinner', 'homeStyle', ...(sumP >= 24 ? ['highProtein'] : [])],
      servings: 1,
      prepTimeMinutes: 20,
      prepMinutes: 6,
      cookMinutes: 14,
      difficulty: 'easy',
      equipment: ['Сковорода', 'Кастрюля / сотейник', 'Нож и доска'],
      storageAdvice: 'До 2 дней в герметичном контейнере при +2…+4°C.',
      budgetTier: 'standard',
      ingredients: ingRows.map(x => ({ foodId: x.foodId, foodName: x.foodName, grams: x.grams })),
      steps: [
        `Подготовьте и промойте основные ингредиенты: ${names.join(', ')}.`,
        'Если среди продуктов есть крупа или паста — отварите до готовности 12–14 минут; белковые компоненты обжарьте или запеките со специями.',
        'Соедините все ингредиенты на сковороде или тарелке, добавьте свежие овощи или зелень и подавайте тёплым.'
      ],
      substitutions: ['Часть гарнира легко заменить на свежие овощи или другую крупу по вкусу.'],
      allergens,
      dietaryTags: [...(sumP >= 24 ? ['highProtein'] : [])],
      totalWeightGrams: totW,
      kcalPerServing: Math.round(sumK),
      proteinPerServing: Math.round(sumP * 10) / 10,
      fatPerServing: Math.round(sumF * 10) / 10,
      carbsPerServing: Math.round(sumC * 10) / 10,
      fiberPerServing: Math.round(sumFib * 10) / 10,
      kcalPer100g: Math.round(sumK * per100),
      proteinPer100g: Math.round(sumP * per100 * 10) / 10,
      fatPer100g: Math.round(sumF * per100 * 10) / 10,
      carbsPer100g: Math.round(sumC * per100 * 10) / 10,
      fiberPer100g: Math.round(sumFib * per100 * 10) / 10,
      nutritionSource: 'Расчёт по ингредиентам (USDA / Скурихин)',
      dishImage: './media/recipes/dish_chicken_buckwheat.jpg',
      isCustom: true
    };
  },

  answerQuery({ query, recipes = [], foods = [], profile = null, fridgeItems = [], excludedIngredients = [] }) {
    const qLow = normText(query);
    const minor = isMinorProfile(profile);
    const allergies = new Set(profile?.allergies || []);
    const exGroups = (excludedIngredients || []).map(x => tokenize(x).map(stemRu)).filter(g => g.length);

    // 1. Weekly menu intent
    if (/(недел|меню|рацион\s+на\s+7|на\s+несколько\s+дней)/u.test(qLow)) {
      return {
        intent: 'weekly_plan',
        needsWeeklyRedirect: true,
        matchedRecipes: recipes.filter(r => !r.allergens?.some(a => allergies.has(a))).slice(0, 4),
        composedRecipe: null,
        replyText: minor
          ? 'Подобрал полноценные рецепты для разнообразного меню на неделю с фокусом на рост и восстановление без ограничительных диет. Нажмите кнопку ниже, чтобы сформировать план питания на 7 дней.'
          : 'Могу сразу сгенерировать сбалансированное меню на неделю с учётом ваших целей, аллергий и продуктов дома. Нажмите «Открыть рацион на неделю» ниже.'
      };
    }

    // 2. Fridge / home products intent
    const askFridge = /(дома|холодильник|есть\s+дома|из\s+того\s+что)/u.test(qLow);
    if (askFridge && fridgeItems.length) {
      const fridgeText = fridgeItems.map(x => x.name).join(', ');
      const ranked = PantryRecipeMatcher.sortAndAnnotate(recipes, fridgeText, {
        excludedList: excludedIngredients,
        allergies: profile?.allergies || []
      }).slice(0, 6);
      return {
        intent: 'fridge',
        needsWeeklyRedirect: false,
        matchedRecipes: ranked.map(x => ({ ...x.recipe, _matchInfo: x.match })),
        composedRecipe: null,
        replyText: ranked.length
          ? `Учёл ${fridgeItems.length} продуктов из вашего холодильника (${fridgeItems.slice(0, 4).map(x => x.name).join(', ')}). Вот лучшие совпадения по составу:`
          : 'По текущим продуктам в холодильнике точных совпадений не нашлось — добавьте базовый гарнир или белок во вкладке «Холодильник».'
      };
    }

    // 3. Extract time constraint & categories
    let maxTime = null;
    const timeMatch = qLow.match(/(?:за|до)\s*(\d+)\s*(?:мин|минут)/u);
    if (timeMatch) maxTime = Number(timeMatch[1]) || null;
    else if (/(быстр|экспресс|скорую)/u.test(qLow)) maxTime = 20;

    let wantCat = '';
    if (/(после\s*трениров|белков|ужин)/u.test(qLow)) wantCat = 'dinner';
    if (/(завтрак|утро|каш|омлет|сырник)/u.test(qLow)) wantCat = 'breakfast';
    if (/(мясн|куриц|индейк|говядин|свинин|гарнир)/u.test(qLow)) wantCat = 'meat';
    if (/(рыб|лосос|семг|треск|кревет|тунец|морепродукт)/u.test(qLow)) wantCat = 'fishSeafood';
    if (/(суп|борщ|щи)/u.test(qLow)) wantCat = 'soup';
    if (/(салат)/u.test(qLow)) wantCat = 'salad';

    // Extract explicit ingredient tokens after "из ...", skipping conversational words
    const chatStop = new Set(['что', 'можно', 'приготовить', 'подбери', 'предложи', 'найди', 'рецепт', 'рецепты', 'блюдо', 'блюда', 'несколько', 'полноценный', 'после', 'тренировки', 'дома', 'есть', 'холодильника', 'который', 'быстро', 'минут', 'гарниром', 'мясных', 'рыбных']);
    const ingTokens = tokenize(qLow)
      .filter(t => !chatStop.has(t) && !/^\d+$/.test(t))
      .map(stemRu);

    // Filter safe recipes
    const safeRecipes = recipes.filter(r => {
      if ((r.allergens || []).some(a => allergies.has(a))) return false;
      if (maxTime && (r.prepTimeMinutes || 99) > maxTime) return false;
      if (exGroups.length) {
        for (const ing of r.ingredients || []) {
          const itoks = tokenize(ing.foodName || '').map(stemRu);
          if (exGroups.some(eg => eg.every(et => itoks.some(it => it === et || (et.length >= 4 && it.startsWith(et.slice(0, 4))))))) {
            return false;
          }
        }
      }
      return true;
    });

    const scored = safeRecipes.map(r => {
      let sc = 0;
      const cats = new Set(r.categories || []);
      if (wantCat && cats.has(wantCat)) sc += 25;
      if (/(после\s*трениров)/u.test(qLow) && cats.has('highProtein')) sc += 22;
      if (/(гарнир|мясных)/u.test(qLow) && cats.has('meat') && (r.carbsPerServing || 0) >= 20) sc += 18;
      if (/(полноцен)/u.test(qLow) && (r.proteinPerServing || 0) >= 22 && (r.carbsPerServing || 0) >= 18) sc += 12;

      const fullSearch = normText(`${r.name} ${(r.ingredients || []).map(i => i.foodName).join(' ')}`);
      const recTokens = tokenize(fullSearch).map(stemRu);
      let ingHits = 0;
      for (const qt of ingTokens) {
        if (recTokens.some(rt => rt === qt || (qt.length >= 4 && rt.startsWith(qt.slice(0, 4))))) {
          ingHits += 1;
          sc += 24;
        }
      }
      return { recipe: r, sc, ingHits };
    });

    const matched = scored
      .filter(x => x.sc > 0)
      .sort((a, b) => b.sc - a.sc || (a.recipe.prepTimeMinutes || 30) - (b.recipe.prepTimeMinutes || 30))
      .slice(0, 6)
      .map(x => x.recipe);

    // If few matches for explicit food tokens, compose a new verified custom recipe directly from foods_ru.json!
    let composedRecipe = null;
    if (ingTokens.length >= 2 && matched.length < 3) {
      const mentionedFoods = [];
      for (const qt of ingTokens) {
        const hitFood = foods.find(f => {
          const ft = tokenize(f.name).map(stemRu);
          return ft.some(x => x === qt || (qt.length >= 4 && x.startsWith(qt.slice(0, 4))));
        });
        if (hitFood && !mentionedFoods.some(x => x.id === hitFood.id)) {
          mentionedFoods.push(hitFood);
        }
      }
      if (mentionedFoods.length >= 2) {
        composedRecipe = this.composeCustomRecipeFromFoods({ mentionedFoods, profile });
      }
    }

    const intro = matched.length
      ? `${minor ? 'Подобрал полноценные питательные варианты без жёстких ограничений: ' : 'Подобрал подходящие блюда из проверенной базы: '}найдено ${matched.length}${maxTime ? ` (до ${maxTime} мин)` : ''}.`
      : composedRecipe
      ? 'Точных совпадений с таким набором в каталоге немного, поэтому я составил новый проверенный рецепт прямо из этих продуктов:'
      : 'Уточните 2–3 продукта (например, «индейка, гречка, томаты») или категорию («суп», «рыба», «ужин после тренировки»).';

    return {
      intent: maxTime ? 'quick' : wantCat || 'search',
      needsWeeklyRedirect: false,
      matchedRecipes: matched,
      composedRecipe,
      replyText: intro
    };
  }
};

/**
 * Derives most frequently logged foods & quick-add items from nutrition history + favorites.
 */
export const PopularFoodsTracker = {
  getQuickFoods(state, allFoods = [], limit = 10) {
    const freq = new Map();
    for (const entry of state.nutritionEntries || []) {
      const name = entry.itemName || entry.title;
      const key = entry.foodId || name;
      if (!key || !name) continue;
      const cur = freq.get(key) || {
        key,
        foodId: entry.foodId || null,
        title: name,
        lastGrams: entry.grams || 150,
        lastPer100: entry.grams > 0
          ? {
              kcal: (entry.kcal / entry.grams) * 100,
              protein: (entry.protein / entry.grams) * 100,
              fat: (entry.fat / entry.grams) * 100,
              carbs: (entry.carbs / entry.grams) * 100,
              fiber: ((entry.fiber || 0) / entry.grams) * 100
            }
          : null,
        count: 0
      };
      cur.count += 1;
      cur.lastGrams = entry.grams || cur.lastGrams;
      freq.set(key, cur);
    }

    const foodById = new Map(allFoods.map(f => [f.id, f]));
    for (const favId of state.favoriteFoodIds || []) {
      const f = foodById.get(favId);
      if (f && !freq.has(favId)) {
        freq.set(favId, {
          key: favId,
          foodId: f.id,
          title: f.name,
          lastGrams: f.defaultServingGrams || f.servingGrams || 100,
          lastPer100: {
            kcal: f.kcalPer100g,
            protein: f.proteinPer100g,
            fat: f.fatPer100g,
            carbs: f.carbsPer100g,
            fiber: f.fiberPer100g
          },
          count: 1
        });
      }
    }

    // Starter staples if user hasn't logged anything yet
    if (freq.size < 4) {
      const staples = ['Куриная грудка варёная', 'Гречневая каша варёная', 'Творог 5%', 'Овсянка на воде', 'Яйцо куриное варёное', 'Банан'];
      for (const name of staples) {
        const found = allFoods.find(f => normText(f.name) === normText(name));
        if (found && !freq.has(found.id)) {
          freq.set(found.id, {
            key: found.id,
            foodId: found.id,
            title: found.name,
            lastGrams: found.defaultServingGrams || found.servingGrams || 150,
            lastPer100: {
              kcal: found.kcalPer100g,
              protein: found.proteinPer100g,
              fat: found.fatPer100g,
              carbs: found.carbsPer100g,
              fiber: found.fiberPer100g
            },
            count: 0
          });
        }
      }
    }

    return Array.from(freq.values())
      .sort((a, b) => b.count - a.count)
      .slice(0, limit);
  }
};
