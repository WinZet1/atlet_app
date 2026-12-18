#!/usr/bin/env python3
"""Atlet AI Food Vision & Nutrition Backend (Python stdlib HTTP server + swappable providers)."""
import json
import os
import re
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FOODS_JSON = os.path.join(ROOT_DIR, "docs", "data", "foods_ru.json")
PROFILES_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "profiles_data")
SYNC_KEY_RE = re.compile(r"^[a-f0-9]{64}$")
MAX_PROFILE_BYTES = 2 * 1024 * 1024


def load_foods():
    if os.path.isfile(FOODS_JSON):
        with open(FOODS_JSON, "r", encoding="utf-8") as f:
            return json.load(f)
    return []


FOODS_DB = load_foods()


def get_config():
    provider = os.environ.get("AI_PROVIDER", "gemini").lower()
    model = os.environ.get("AI_MODEL") or ("gemini-4-hydrogen" if provider == "gemini" else "gpt-4.1-mini")
    has_key = bool(os.environ.get("GEMINI_API_KEY") if provider == "gemini" else os.environ.get("OPENAI_API_KEY"))
    return {
        "ok": True,
        "provider": provider,
        "model": model,
        "hasVisionKey": has_key,
        "hasUsdaKey": bool(os.environ.get("USDA_API_KEY")),
        "hasProfileSync": True,
        "version": "2.1-py",
    }


def reconcile_ingredient_shares(ingredients, total_grams):
    clean = [i for i in (ingredients or []) if isinstance(i, dict) and i.get("nameRu")]
    if not clean:
        return []
    raw_sum = sum(max(1.0, float(i.get("estimatedSharePercent", 0) or 0)) for i in clean)
    assigned = 0
    out = []
    for idx, item in enumerate(clean):
        share = max(1.0, float(item.get("estimatedSharePercent", 0) or 0)) / max(1.0, raw_sum)
        if idx == len(clean) - 1:
            grams = max(1, round(total_grams - assigned))
        else:
            grams = max(1, round(total_grams * share))
        assigned += grams
        out.append(
            {
                "nameRu": item["nameRu"],
                "canonicalFoodIdHint": item.get("canonicalFoodIdHint", ""),
                "estimatedSharePercent": round(share * 100.0, 1),
                "grams": grams,
                "state": item.get("state", "cooked"),
                "cookingNotes": item.get("cookingNotes", ""),
            }
        )
    return out


def match_food_in_db(name_ru, hint="", state="cooked", foods=None):
    pool = foods if foods is not None else FOODS_DB
    if hint:
        for f in pool:
            if f["id"] == hint:
                return f
    q = (name_ru or "").lower().replace("ё", "е").strip()
    tokens = [t for t in q.replace("(", " ").replace(")", " ").split() if len(t) >= 3]
    best = None
    best_score = -1
    for f in pool:
        fname = f["name"].lower().replace("ё", "е")
        score = 0
        if q and q in fname:
            score += 40
        hits = sum(1 for t in tokens if (t in fname or (len(t) >= 4 and t[:4] in fname)))
        score += hits * 15
        if hits > 0:
            fstate = f.get("state")
            if fstate == state:
                score += 45
            elif (state == "raw" and fstate == "cooked") or (state == "cooked" and fstate == "raw"):
                score -= 20
        if score > best_score and hits > 0:
            best_score = score
            best = f
    return best


def call_provider(prompt, image_base64=None, mime_type="image/jpeg", expect_json=True):
    cfg = get_config()
    provider = cfg["provider"]
    model = cfg["model"]

    if provider == "gemini":
        api_key = os.environ.get("GEMINI_API_KEY", "").strip()
        if not api_key:
            raise RuntimeError("Не задана переменная окружения GEMINI_API_KEY.")
        inp = (
            [
                {"type": "text", "text": prompt},
                {"type": "image", "data": image_base64, "mime_type": mime_type},
            ]
            if image_base64
            else prompt
        )
        payload = {"model": model, "input": inp, "store": False}
        if expect_json:
            payload["response_format"] = {"type": "text", "mime_type": "application/json"}
        req = urllib.request.Request(
            "https://generativelanguage.googleapis.com/v1/interactions",
            data=json.dumps(payload).encode("utf-8"),
            headers={"Content-Type": "application/json", "x-goog-api-key": api_key},
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=25) as r:
            data = json.loads(r.read().decode("utf-8"))
        text = data.get("output_text") or ""
        if not text:
            text = "".join(
                p.get("text", "")
                for o in data.get("outputs", [])
                for p in o.get("content", [])
                if p.get("type") == "text"
            )
        return json.loads(text) if expect_json else text

    api_key = os.environ.get("OPENAI_API_KEY", "").strip()
    if not api_key:
        raise RuntimeError("Не задана переменная окружения OPENAI_API_KEY.")
    base_url = os.environ.get("OPENAI_BASE_URL", "https://api.openai.com/v1").rstrip("/")
    content = (
        [
            {"type": "text", "text": prompt},
            {"type": "image_url", "image_url": {"url": f"data:{mime_type};base64,{image_base64}", "detail": "high"}},
        ]
        if image_base64
        else prompt
    )
    payload = {"model": model, "messages": [{"role": "user", "content": content}], "temperature": 0.2}
    if expect_json:
        payload["response_format"] = {"type": "json_object"}
    req = urllib.request.Request(
        f"{base_url}/chat/completions",
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json", "Authorization": f"Bearer {api_key}"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=25) as r:
        data = json.loads(r.read().decode("utf-8"))
    text = data["choices"][0]["message"]["content"]
    return json.loads(text) if expect_json else text


def analyze_photo_request(body, model_caller=call_provider, foods=None):
    if body.get("consentGranted") is not True:
        return 403, {"error": "Требуется согласие пользователя на передачу фото внешнему ИИ."}
    total_grams = body.get("totalGrams")
    if not body.get("imageBase64") or not isinstance(total_grams, (int, float)) or total_grams <= 0:
        return 400, {"error": "Передайте imageBase64 и положительную массу порции totalGrams."}

    local_hyp = body.get("localHypothesis") if isinstance(body.get("localHypothesis"), dict) else None
    hyp_note = ""
    if local_hyp and local_hyp.get("dishName"):
        alts = ", ".join(str(x) for x in (local_hyp.get("alternatives") or [])[:4])
        hyp_note = (
            f" Предварительный локальный анализ на устройстве: «{local_hyp.get('dishName')}» "
            f"(уверенность {local_hyp.get('confidence', '?')}, альтернативы: {alts}). "
            "Проверь критически по изображению и уточни, если модель ошиблась."
        )
    prompt = (
        f"Проанализируй фото блюда общей массой {total_grams} г (способ: {body.get('cookingMethodHint', 'не указан')}, "
        f"подсказка: {body.get('packagingHint', 'нет')}).{hyp_note} Верни JSON с полями dishName, dishCategory, cookingMethod, confidence, "
        "isBlurryOrUnreadable, unreadableReason, hasHiddenOilOrSauce, ingredients (nameRu, canonicalFoodIdHint, estimatedSharePercent, state), "
        "alternatives, clarifyingQuestions."
    )
    ai = model_caller(prompt, image_base64=body["imageBase64"], mime_type=body.get("mimeType", "image/jpeg"), expect_json=True)
    reconciled = reconcile_ingredient_shares(ai.get("ingredients", []), float(total_grams))
    for ing in reconciled:
        matched = match_food_in_db(ing["nameRu"], ing.get("canonicalFoodIdHint", ""), ing.get("state", "cooked"), foods=foods)
        if matched:
            ing["matchedFoodId"] = matched["id"]
            ing["nutritionSource"] = matched.get("nutritionSource", "USDA / Скурихин")
    ai["ingredients"] = reconciled
    ai["totalGrams"] = float(total_grams)
    cfg = get_config()
    ai["provider"] = cfg["provider"]
    ai["model"] = cfg["model"]
    return 200, ai


def analyze_label_request(body, model_caller=call_provider):
    if body.get("consentGranted") is not True:
        return 403, {"error": "Требуется согласие пользователя."}
    if not body.get("imageBase64"):
        return 400, {"error": "Не передана фотография этикетки."}
    prompt = "Распознай этикетку продукта (на 100 г): верни JSON name, brand, kcalPer100g, proteinPer100g, fatPer100g, carbsPer100g, fiberPer100g, servingGrams, allergens, confidence, isUnreadable, unreadableReason."
    ai = model_caller(prompt, image_base64=body["imageBase64"], mime_type=body.get("mimeType", "image/jpeg"), expect_json=True)
    return 200, ai


def sync_profile_request(body, store_dir=None):
    if body.get("consentGranted") is not True:
        return 403, {"error": "Требуется согласие пользователя на облачное сохранение."}
    sync_key = str(body.get("syncKey", "")).strip().lower()
    if not SYNC_KEY_RE.match(sync_key):
        return 400, {"error": "Некорректный ключ синхронизации (ожидается SHA-256)."}
    payload = body.get("payload")
    if not isinstance(payload, dict) or not isinstance(payload.get("profile"), dict):
        return 400, {"error": "Отсутствуют корректные данные профиля в payload."}

    target_dir = store_dir or os.environ.get("PROFILES_DATA_DIR") or PROFILES_DIR
    os.makedirs(target_dir, exist_ok=True)
    record = {
        "username": str(body.get("username", "")).strip()[:32],
        "displayName": str(body.get("displayName", "")).strip()[:64],
        "updatedAt": str(body.get("updatedAt", "")).strip()[:40],
        "appVersion": str(body.get("appVersion", "")).strip()[:24],
        "savedAt": datetime.now(timezone.utc).isoformat(),
        "payload": payload,
    }
    raw_bytes = json.dumps(record, ensure_ascii=False).encode("utf-8")
    if len(raw_bytes) > MAX_PROFILE_BYTES:
        return 413, {"error": "Размер резервной копии профиля превышает лимит 2 МБ."}

    target_path = os.path.join(target_dir, f"{sync_key}.json")
    tmp_path = f"{target_path}.tmp"
    with open(tmp_path, "wb") as f:
        f.write(raw_bytes)
    os.replace(tmp_path, target_path)
    return 200, {
        "ok": True,
        "username": record["username"],
        "displayName": record["displayName"],
        "savedAt": record["savedAt"],
        "sizeBytes": len(raw_bytes),
    }


def pull_profile_request(body, store_dir=None):
    if body.get("consentGranted") is not True:
        return 403, {"error": "Требуется согласие пользователя на загрузку профиля."}
    sync_key = str(body.get("syncKey", "")).strip().lower()
    if not SYNC_KEY_RE.match(sync_key):
        return 400, {"error": "Некорректный ключ синхронизации (ожидается SHA-256)."}

    target_dir = store_dir or os.environ.get("PROFILES_DATA_DIR") or PROFILES_DIR
    target_path = os.path.join(target_dir, f"{sync_key}.json")
    if not os.path.isfile(target_path):
        return 404, {"error": "Профиль не найден на сервере. Проверьте логин и пароль синхронизации."}
    with open(target_path, "r", encoding="utf-8") as f:
        record = json.load(f)
    return 200, {"ok": True, **record}


def analyze_text_request(body, model_caller=call_provider):
    if body.get("consentGranted") is not True:
        return 403, {"error": "Требуется согласие пользователя."}
    txt = str(body.get("text", "")).strip()
    if not txt:
        return 400, {"error": "Введите описание приёма пищи."}
    prompt = f'Разбери приём пищи на ингредиенты в граммах (JSON dishName, cookingMethod, ingredients:[nameRu, grams, state]): "{txt}"'
    ai = model_caller(prompt, expect_json=True)
    return 200, ai


class AtletHandler(BaseHTTPRequestHandler):
    def _send_json(self, code, payload):
        raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Access-Control-Allow-Origin", os.environ.get("ALLOWED_ORIGIN", "*"))
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type, Authorization")
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def do_OPTIONS(self):
        self._send_json(204, {})

    def do_GET(self):
        parsed = urllib.parse.urlparse(self.path)
        if parsed.path == "/api/health":
            self._send_json(200, get_config())
            return
        if parsed.path == "/api/nutrition/usda-search":
            q = urllib.parse.parse_qs(parsed.query).get("q", [""])[0].strip()
            if not q:
                self._send_json(200, {"foods": []})
                return
            key = os.environ.get("USDA_API_KEY", "DEMO_KEY")
            url = f"https://api.nal.usda.gov/fdc/v1/foods/search?api_key={urllib.parse.quote(key)}&query={urllib.parse.quote(q)}&pageSize=12&dataType=Foundation,SR%20Legacy,Branded"
            try:
                with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "AtletBackend/2.0"}), timeout=12) as r:
                    data = json.loads(r.read().decode("utf-8"))
                foods = []
                for f in data.get("foods", []):
                    def nut(num):
                        return next((n.get("value", 0) for n in f.get("foodNutrients", []) if n.get("nutrientNumber") == str(num) or n.get("nutrientId") == num), 0)
                    foods.append({
                        "id": f"usda_{f.get('fdcId')}",
                        "name": f.get("description", ""),
                        "brand": f.get("brandOwner", ""),
                        "kcalPer100g": round(nut("208") or nut(1008) or 0),
                        "proteinPer100g": round(float(nut("203") or nut(1003) or 0), 1),
                        "fatPer100g": round(float(nut("204") or nut(1004) or 0), 1),
                        "carbsPer100g": round(float(nut("205") or nut(1005) or 0), 1),
                        "fiberPer100g": round(float(nut("291") or nut(1079) or 0), 1),
                        "nutritionSource": "USDA FoodData Central",
                    })
                self._send_json(200, {"foods": foods})
            except Exception as exc:
                self._send_json(502, {"error": str(exc), "foods": []})
            return
        self._send_json(404, {"error": "Not found"})

    def do_POST(self):
        length = int(self.headers.get("Content-Length", 0))
        body = json.loads(self.rfile.read(length).decode("utf-8")) if length > 0 else {}
        try:
            if self.path == "/api/food/analyze-photo":
                code, out = analyze_photo_request(body)
            elif self.path == "/api/food/analyze-label":
                code, out = analyze_label_request(body)
            elif self.path == "/api/food/analyze-text":
                code, out = analyze_text_request(body)
            elif self.path == "/api/profile/sync":
                code, out = sync_profile_request(body)
            elif self.path == "/api/profile/pull":
                code, out = pull_profile_request(body)
            elif self.path == "/api/ai/chat":
                if body.get("consentGranted") is not True:
                    code, out = 403, {"error": "Требуется согласие пользователя."}
                else:
                    msg = str(body.get("message", "")).strip()
                    reply = call_provider(f"Ты спортивный консультант «Атлет». Вопрос: {msg}", expect_json=False)
                    code, out = 200, {"reply": reply}
            else:
                code, out = 404, {"error": "Unknown route"}
            self._send_json(code, out)
        except Exception as exc:
            self._send_json(502, {"error": str(exc)})


if __name__ == "__main__":
    port = int(os.environ.get("PORT", "8787"))
    print(f"Atlet AI backend listening on http://127.0.0.1:{port} ({get_config()['provider']} / {get_config()['model']})")
    ThreadingHTTPServer(("127.0.0.1", port), AtletHandler).serve_forever()
