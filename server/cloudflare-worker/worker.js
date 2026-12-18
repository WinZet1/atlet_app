/**
 * Atlet AI Food Vision & Nutrition Proxy — Cloudflare Worker
 * Supports swappable multimodal providers:
 *   AI_PROVIDER = "gemini" (default, Gemini Interactions API, model: gemini-4-hydrogen)
 *               | "openai" (model: gpt-4.1-mini / gpt-4o-mini)
 *               | "openai_compatible"
 * Zero secrets live in client code. All keys stay in Cloudflare Worker Secrets.
 */

const FOOD_PHOTO_SCHEMA = {
  type: 'object',
  additionalProperties: false,
  required: ['dishName', 'dishCategory', 'cookingMethod', 'confidence', 'isBlurryOrUnreadable', 'ingredients', 'alternatives', 'clarifyingQuestions'],
  properties: {
    dishName: { type: 'string', description: 'Название распознанного блюда на русском языке' },
    dishCategory: { type: 'string', description: 'Категория блюда' },
    cookingMethod: { type: 'string', enum: ['raw', 'boiled', 'steamed', 'grilled', 'baked', 'fried', 'stewed', 'mixed'] },
    confidence: { type: 'number', description: 'Уверенность от 0 до 1' },
    isBlurryOrUnreadable: { type: 'boolean', description: 'True если фото размыто, слишком тёмное или на нём нет еды' },
    unreadableReason: { type: 'string', description: 'Причина невозможности распознать фото, если применимо' },
    hasHiddenOilOrSauce: { type: 'boolean', description: 'Есть ли вероятное добавленное масло, соус или заправка' },
    packagingHintDetected: { type: 'string', description: 'Заметки с упаковки или меню, если видны на фото' },
    ingredients: {
      type: 'array',
      items: {
        type: 'object',
        additionalProperties: false,
        required: ['nameRu', 'canonicalFoodIdHint', 'estimatedSharePercent', 'state', 'cookingNotes'],
        properties: {
          nameRu: { type: 'string' },
          canonicalFoodIdHint: { type: 'string', description: 'Подходящий ключ продукта, например chicken_breast_cooked, buckwheat_cooked, olive_oil' },
          estimatedSharePercent: { type: 'number', description: 'Оценка доли ингредиента от общей массы тарелки (сумма ~100)' },
          state: { type: 'string', enum: ['raw', 'cooked', 'ready'] },
          cookingNotes: { type: 'string' }
        }
      }
    },
    alternatives: {
      type: 'array',
      items: {
        type: 'object',
        additionalProperties: false,
        required: ['dishName', 'confidence', 'reason'],
        properties: {
          dishName: { type: 'string' },
          confidence: { type: 'number' },
          reason: { type: 'string' }
        }
      }
    },
    clarifyingQuestions: {
      type: 'array',
      items: { type: 'string' }
    }
  }
};

const LABEL_OCR_SCHEMA = {
  type: 'object',
  additionalProperties: false,
  required: ['name', 'kcalPer100g', 'proteinPer100g', 'fatPer100g', 'carbsPer100g', 'confidence', 'isUnreadable'],
  properties: {
    name: { type: 'string' },
    brand: { type: 'string' },
    kcalPer100g: { type: 'number' },
    proteinPer100g: { type: 'number' },
    fatPer100g: { type: 'number' },
    carbsPer100g: { type: 'number' },
    fiberPer100g: { type: 'number' },
    servingGrams: { type: 'number' },
    allergens: { type: 'array', items: { type: 'string' } },
    confidence: { type: 'number' },
    isUnreadable: { type: 'boolean' },
    unreadableReason: { type: 'string' }
  }
};

const TEXT_MEAL_SCHEMA = {
  type: 'object',
  additionalProperties: false,
  required: ['dishName', 'cookingMethod', 'ingredients'],
  properties: {
    dishName: { type: 'string' },
    cookingMethod: { type: 'string', enum: ['raw', 'boiled', 'steamed', 'grilled', 'baked', 'fried', 'stewed', 'mixed'] },
    ingredients: {
      type: 'array',
      items: {
        type: 'object',
        additionalProperties: false,
        required: ['nameRu', 'grams', 'state'],
        properties: {
          nameRu: { type: 'string' },
          grams: { type: 'number' },
          state: { type: 'string', enum: ['raw', 'cooked', 'ready'] }
        }
      }
    }
  }
};

function corsHeaders(env, request) {
  const origin = request.headers.get('Origin') || '*';
  const allowed = env.ALLOWED_ORIGIN || '*';
  const allowOrigin = allowed === '*' ? '*' : (origin === allowed ? origin : allowed);
  return {
    'Access-Control-Allow-Origin': allowOrigin,
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type, Authorization',
    'Content-Type': 'application/json; charset=utf-8'
  };
}

function jsonResponse(payload, status, env, request) {
  return new Response(JSON.stringify(payload), { status, headers: corsHeaders(env, request) });
}

function getProviderConfig(env) {
  const provider = (env.AI_PROVIDER || 'gemini').toLowerCase();
  const model = env.AI_MODEL || (provider === 'gemini' ? 'gemini-4-hydrogen' : 'gpt-4.1-mini');
  return {
    provider,
    model,
    hasVisionKey: provider === 'gemini' ? Boolean(env.GEMINI_API_KEY) : Boolean(env.OPENAI_API_KEY),
    hasUsdaKey: Boolean(env.USDA_API_KEY),
    hasProfileSync: Boolean(env.PROFILES_KV)
  };
}

async function callModel(env, { prompt, imageBase64 = null, mimeType = 'image/jpeg', schema = null }) {
  const cfg = getProviderConfig(env);
  if (cfg.provider === 'gemini') {
    if (!env.GEMINI_API_KEY) {
      throw new Error('На сервере не настроен GEMINI_API_KEY.');
    }
    const input = imageBase64
      ? [
          { type: 'text', text: prompt },
          { type: 'image', data: imageBase64, mime_type: mimeType }
        ]
      : prompt;

    const body = { model: cfg.model, input, store: false };
    if (schema) {
      body.response_format = { type: 'text', mime_type: 'application/json', schema };
    }
    const res = await fetch('https://generativelanguage.googleapis.com/v1/interactions', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': env.GEMINI_API_KEY
      },
      body: JSON.stringify(body)
    });
    const data = await res.json().catch(() => ({}));
    if (!res.ok) {
      throw new Error(data?.error?.message || `Gemini API HTTP ${res.status}`);
    }
    const text =
      data.output_text ||
      (data.outputs || [])
        .flatMap((o) => o.content || [])
        .filter((p) => p.type === 'text')
        .map((p) => p.text)
        .join('') ||
      '';
    return schema ? JSON.parse(text) : text;
  }

  // OpenAI or OpenAI-compatible provider
  if (!env.OPENAI_API_KEY) {
    throw new Error('На сервере не настроен OPENAI_API_KEY.');
  }
  const baseUrl = (env.OPENAI_BASE_URL || 'https://api.openai.com/v1').replace(/\/$/, '');
  const content = imageBase64
    ? [
        { type: 'text', text: prompt },
        { type: 'image_url', image_url: { url: `data:${mimeType};base64,${imageBase64}`, detail: 'high' } }
      ]
    : prompt;

  const body = {
    model: cfg.model,
    messages: [{ role: 'user', content }],
    temperature: 0.2
  };
  if (schema) {
    body.response_format = {
      type: 'json_schema',
      json_schema: { name: 'atlet_structured_output', strict: true, schema }
    };
  }
  const res = await fetch(`${baseUrl}/chat/completions`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${env.OPENAI_API_KEY}`
    },
    body: JSON.stringify(body)
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok) {
    throw new Error(data?.error?.message || `Provider HTTP ${res.status}`);
  }
  const text = data.choices?.[0]?.message?.content || '';
  return schema ? JSON.parse(text) : text;
}

function normalizeIngredientShares(ingredients, totalGrams) {
  const clean = (ingredients || []).filter((i) => i && i.nameRu);
  if (!clean.length) return [];
  const rawSum = clean.reduce((acc, i) => acc + Math.max(1, Number(i.estimatedSharePercent) || 0), 0);
  let assigned = 0;
  const result = clean.map((item, idx) => {
    const share = Math.max(1, Number(item.estimatedSharePercent) || 0) / Math.max(1, rawSum);
    let grams = idx === clean.length - 1 ? Math.max(1, Math.round(totalGrams - assigned)) : Math.max(1, Math.round(totalGrams * share));
    assigned += grams;
    return {
      nameRu: item.nameRu,
      canonicalFoodIdHint: item.canonicalFoodIdHint || '',
      estimatedSharePercent: Math.round(share * 1000) / 10,
      grams,
      state: item.state || 'cooked',
      cookingNotes: item.cookingNotes || ''
    };
  });
  return result;
}

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: corsHeaders(env, request) });
    }

    const url = new URL(request.url);
    const cfg = getProviderConfig(env);

    if (request.method === 'GET' && url.pathname === '/api/health') {
      return jsonResponse({ ok: true, ...cfg, version: '2.0' }, 200, env, request);
    }

    if (request.method === 'GET' && url.pathname === '/api/nutrition/usda-search') {
      const q = (url.searchParams.get('q') || '').trim();
      if (!q) return jsonResponse({ foods: [] }, 200, env, request);
      const key = env.USDA_API_KEY || 'DEMO_KEY';
      const uRes = await fetch(
        `https://api.nal.usda.gov/fdc/v1/foods/search?api_key=${encodeURIComponent(key)}&query=${encodeURIComponent(q)}&pageSize=12&dataType=Foundation,SR%20Legacy,Branded`
      );
      if (!uRes.ok) {
        return jsonResponse({ error: `USDA API HTTP ${uRes.status}`, foods: [] }, uRes.status, env, request);
      }
      const data = await uRes.json();
      const foods = (data.foods || []).map((f) => {
        const nut = (num) => f.foodNutrients?.find((n) => n.nutrientNumber === num || n.nutrientId === num)?.value || 0;
        return {
          id: `usda_${f.fdcId}`,
          name: f.description,
          brand: f.brandOwner || '',
          kcalPer100g: Math.round(nut('208') || nut(1008) || 0),
          proteinPer100g: Math.round((nut('203') || nut(1003) || 0) * 10) / 10,
          fatPer100g: Math.round((nut('204') || nut(1004) || 0) * 10) / 10,
          carbsPer100g: Math.round((nut('205') || nut(1005) || 0) * 10) / 10,
          fiberPer100g: Math.round((nut('291') || nut(1079) || 0) * 10) / 10,
          nutritionSource: 'USDA FoodData Central'
        };
      });
      return jsonResponse({ foods }, 200, env, request);
    }

    if (request.method !== 'POST') {
      return jsonResponse({ error: 'Method not allowed' }, 405, env, request);
    }

    const body = await request.json().catch(() => null);
    if (!body) return jsonResponse({ error: 'Некорректное JSON-тело запроса' }, 400, env, request);

    if (body.consentGranted !== true) {
      return jsonResponse({ error: 'Требуется явное согласие пользователя перед отправкой данных внешнему ИИ.' }, 403, env, request);
    }

    try {
      if (url.pathname === '/api/food/analyze-photo') {
        const totalGrams = Number(body.totalGrams);
        if (!body.imageBase64 || !Number.isFinite(totalGrams) || totalGrams <= 0) {
          return jsonResponse({ error: 'Необходимо передать изображение и массу порции (totalGrams > 0).' }, 400, env, request);
        }
        const hyp = body.localHypothesis && typeof body.localHypothesis === 'object' ? body.localHypothesis : null;
        const hypText = hyp?.dishName
          ? `Локальная гипотеза на устройстве: «${hyp.dishName}» (уверенность ${hyp.confidence ?? '?'}, альтернативы: ${(hyp.alternatives || []).slice(0, 4).join(', ')}). Проверь критически по фото и исправь, если модель ошиблась.`
          : '';
        const prompt = [
          'Ты эксперт по кулинарии и визуальному анализу блюд. Не выдумывай точные граммы или калории с потолка.',
          `Пользователь указал общую массу порции на тарелке: ${totalGrams} г. Предпочтение способа приготовления: ${body.cookingMethodHint || 'не указано'}. Доп. текст с упаковки/контекст: ${body.packagingHint || 'нет'}.`,
          hypText,
          'Задачи:',
          '1. Определи блюдо на русском языке, его категорию и вероятный способ приготовления.',
          '2. Если изображение размыто, тёмное, нечитаемое или на нём не еда — выставь isBlurryOrUnreadable=true и опиши причину.',
          '3. Разложи блюдо на видимые и вероятные скрытые компоненты (масло при жарке, соус/заправка в салате) с относительными долями в процентах (сумма ~100). Обязательно учитывай состояние (raw/cooked/ready).',
          '4. Если блюдо неоднозначно (например, курица vs индейка, сливки vs сметана, рис vs киноа), добавь 2–3 альтернативы и задай уточняющие вопросы (про масло, соус, начинку).'
        ].join('\n');

        const ai = await callModel(env, {
          prompt,
          imageBase64: body.imageBase64,
          mimeType: body.mimeType || 'image/jpeg',
          schema: FOOD_PHOTO_SCHEMA
        });
        ai.ingredients = normalizeIngredientShares(ai.ingredients, totalGrams);
        ai.totalGrams = totalGrams;
        ai.provider = cfg.provider;
        ai.model = cfg.model;
        return jsonResponse(ai, 200, env, request);
      }

      if (url.pathname === '/api/food/analyze-label') {
        if (!body.imageBase64) {
          return jsonResponse({ error: 'Необходимо передать фотографию этикетки.' }, 400, env, request);
        }
        const prompt =
          'Извлеки с фотографии этикетки продукта название, бренд (если есть), пищевую ценность строго на 100 г (kcalPer100g, proteinPer100g, fatPer100g, carbsPer100g, fiberPer100g), массу порции и возможные аллергены. Если цифры нечитаемы, установи isUnreadable=true и укажи причину.';
        const ai = await callModel(env, {
          prompt,
          imageBase64: body.imageBase64,
          mimeType: body.mimeType || 'image/jpeg',
          schema: LABEL_OCR_SCHEMA
        });
        return jsonResponse({ ...ai, provider: cfg.provider, model: cfg.model }, 200, env, request);
      }

      if (url.pathname === '/api/food/analyze-text') {
        const text = String(body.text || '').trim();
        if (!text) return jsonResponse({ error: 'Введите текстовое описание приёма пищи.' }, 400, env, request);
        const prompt = `Разбери описание приёма пищи на русском языке на конкретные продукты и их граммовку (учитывая сырой/готовый вид): "${text}"`;
        const ai = await callModel(env, { prompt, schema: TEXT_MEAL_SCHEMA });
        return jsonResponse({ ...ai, provider: cfg.provider, model: cfg.model }, 200, env, request);
      }

      if (url.pathname === '/api/profile/sync') {
        if (!env.PROFILES_KV) {
          return jsonResponse({ error: 'Облачное хранилище PROFILES_KV не подключено в wrangler.toml.' }, 501, env, request);
        }
        const syncKey = String(body.syncKey || '').trim().toLowerCase();
        if (!/^[a-f0-9]{64}$/.test(syncKey)) {
          return jsonResponse({ error: 'Некорректный ключ синхронизации.' }, 400, env, request);
        }
        if (!body.payload || typeof body.payload !== 'object' || !body.payload.profile) {
          return jsonResponse({ error: 'Отсутствуют данные профиля.' }, 400, env, request);
        }
        const record = {
          username: String(body.username || '').slice(0, 32),
          displayName: String(body.displayName || '').slice(0, 64),
          updatedAt: String(body.updatedAt || '').slice(0, 40),
          appVersion: String(body.appVersion || '').slice(0, 24),
          savedAt: new Date().toISOString(),
          payload: body.payload
        };
        const serialized = JSON.stringify(record);
        if (serialized.length > 2 * 1024 * 1024) {
          return jsonResponse({ error: 'Размер профиля превышает лимит 2 МБ.' }, 413, env, request);
        }
        await env.PROFILES_KV.put(`prof:${syncKey}`, serialized);
        return jsonResponse({ ok: true, savedAt: record.savedAt }, 200, env, request);
      }

      if (url.pathname === '/api/profile/pull') {
        if (!env.PROFILES_KV) {
          return jsonResponse({ error: 'Облачное хранилище PROFILES_KV не подключено в wrangler.toml.' }, 501, env, request);
        }
        const syncKey = String(body.syncKey || '').trim().toLowerCase();
        if (!/^[a-f0-9]{64}$/.test(syncKey)) {
          return jsonResponse({ error: 'Некорректный ключ синхронизации.' }, 400, env, request);
        }
        const raw = await env.PROFILES_KV.get(`prof:${syncKey}`);
        if (!raw) {
          return jsonResponse({ error: 'Профиль не найден в облаке. Проверьте логин и пароль.' }, 404, env, request);
        }
        const record = JSON.parse(raw);
        return jsonResponse({ ok: true, ...record }, 200, env, request);
      }

      if (url.pathname === '/api/ai/chat') {
        const message = String(body.message || '').trim();
        if (!message) return jsonResponse({ error: 'Пустое сообщение.' }, 400, env, request);
        const prompt = `Ты спортивный консультант по силовым тренировкам и научно обоснованному питанию «Атлет». Отвечай кратко, по делу и безопасно (не ставь диагнозы, не советуй тренироваться через боль; для несовершеннолетних запрещены дефициты калорий и ограничительные диеты).\nКонтекст пользователя: ${body.userContext || 'не передан'}\nВопрос: ${message}`;
        const reply = await callModel(env, { prompt });
        return jsonResponse({ reply, provider: cfg.provider, model: cfg.model }, 200, env, request);
      }

      return jsonResponse({ error: 'Неизвестный маршрут' }, 404, env, request);
    } catch (err) {
      return jsonResponse({ error: err?.message || 'Внутренняя ошибка сервера ИИ' }, 502, env, request);
    }
  }
};
