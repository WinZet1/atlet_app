# Серверный шлюз ИИ-распознавания еды и базы USDA для «Атлет»

API-ключи нейросетей и USDA FoodData Central **никогда** не хранятся в исходном коде мобильного/веб-приложения (`docs/` или `Atlet/`). Приложение отправляет фото тарелки/этикетки и текстовые запросы на ваш сервер, а сервер безопасно вызывает выбранную модель и при необходимости обращается к USDA FoodData Central.

---

## Сравнение мультимодальных моделей для анализа еды по фото

| Модель | Провайдер | Скорость | Примерная стоимость (1M input / output) | Точность по тарелке | Structured JSON | Рекомендация |
|---|---|---|---|---|---|---|
| **`gemini-4-hydrogen`** | Google Gemini | Высокая | Оптимальный баланс | Отличная (сложные смешанные блюда, гарниры, соусы) | `response_format` JSON Schema | **Основной выбор по умолчанию** |
| `gemini-3.5-flash-lite` | Google Gemini | Максимальная | Минимальная | Хорошая для простых блюд и OCR этикеток | `response_format` JSON Schema | Для максимальной экономии |
| `gpt-4.1-mini` / `gpt-4o-mini` | OpenAI | Высокая | Низкая (~$0.15–$0.75 input) | Очень хорошая | Строгий `json_schema: strict` | Альтернативный провайдер |

Переключение модели или провайдера выполняется **одной переменной окружения** (`AI_PROVIDER` и `AI_MODEL`) без изменения кода приложения.

---

## Вариант 1 — Бесплатный деплой на Cloudflare Workers (для работы на iPhone 17 с GitHub Pages)

1. Установите Node.js (если ещё не установлен) и перейдите в папку `server/cloudflare-worker`:
   ```powershell
   cd c:\gym_app\server\cloudflare-worker
   npx wrangler login
   ```
2. Добавьте ключ выбранной модели в секреты Cloudflare (он не попадёт в Git):
   ```powershell
   npx wrangler secret put GEMINI_API_KEY
   ```
   *(Опционально для USDA FoodData Central: `npx wrangler secret put USDA_API_KEY`, бесплатный ключ можно получить на `https://fdc.nal.usda.gov/api-guide.html`.)*
3. Разверните воркер:
   ```powershell
   npx wrangler deploy
   ```
4. Скопируйте полученный HTTPS-адрес (например `https://atlet-ai-proxy.<ваш-логин>.workers.dev`) и вставьте его в приложении **«Атлет» → Профиль → Настройки → Сервер ИИ и распознавания** → **«Проверить подключение»**.

### Как переключить модель на OpenAI без правки приложения
Задайте в `wrangler.toml` (или в панели Cloudflare):
- `AI_PROVIDER = "openai"`
- `AI_MODEL = "gpt-4.1-mini"`
и добавьте секрет `npx wrangler secret put OPENAI_API_KEY`.

---

## Вариант 2 — Локальный запуск на Windows 11 (Python 3.10+, без установки библиотек)

```powershell
$env:AI_PROVIDER = "gemini"
$env:AI_MODEL = "gemini-4-hydrogen"
$env:GEMINI_API_KEY = "ВАШ_КЛЮЧ_GEMINI"
python c:\gym_app\server\python-backend\app.py
```

Сервер запустится на `http://127.0.0.1:8787` (удобно для локальной отладки с ПК; для iPhone в сети используйте Cloudflare Worker с HTTPS).

## Облачная синхронизация профилей

Оба бэкенда поддерживают маршруты `POST /api/profile/sync` и `POST /api/profile/pull` (хранение по SHA-256 `syncKey` без пароля в открытом виде):
- В Python-бэкенде профили сохраняются автоматически в папку `server/python-backend/profiles_data/`.
- В Cloudflare Worker создайте KV-пространство `npx wrangler kv namespace create PROFILES_KV` и раскомментируйте секцию `[[kv_namespaces]]` в `wrangler.toml`.
