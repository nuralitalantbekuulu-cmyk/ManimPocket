# ManimPocket

Кроссплатформенное мобильное EdTech-приложение (**Flutter 3.x + FastAPI + `manim-voiceover` + FFmpeg**) для интерактивного изучения **Manim Community Edition** и создания математических анимаций с полноценной озвучкой прямо со смартфона.

## Структура монорепозитория

- `mobile_app/` — Flutter (Android / iOS / Web):
  - **Уроки (`/learn`)**: 5 уровней микро-уроков с аудио-объяснением, *fill-in-the-blank*, *code blocks* и *Live Challenge*.
  - **Песочница (`/playground`)**: сворачиваемый плеер, вкладки **Код** (подсветка + Accessory Bar), **Озвучка** (AI-TTS RU/EN/KY/TR + микрофон с waveform + auto-ducking/SRT), **Параметры** (Visual Tweaker + `16:9` / `9:16` / `1:1`), **AI Copilot** и встроенный **1-Tap AI Fix** баннер.
  - **Шаблоны (`/templates`)**: готовые сцены по математике, физике и алгоритмам.
  - **Профиль (`/profile`)**: streak, XP, оффлайн-режим и живое переключение языка (**Русский / Кыргызча / English**).
  - `ManimApiClient`: HTTP + WebSocket клиент к FastAPI с автоматическим оффлайн-fallback.
- `backend/` — FastAPI + Pydantic v2 + Sliding-Window Rate Limiter (`429`) + AST-валидатор + Celery worker + AI Copilot (`/api/v1/copilot/generate`, `/api/v1/copilot/fix-error`) + FCM push payload.
- `renderer/` — двухфазный изолированный Docker-рендерер (`manimcommunity/manim:v0.19.0`, `manim-voiceover`, Edge-TTS, `CachedAudioService`, FFmpeg `sidechaincompress` auto-ducking, `MarginV=190` safe-zone субтитры для `9:16`).
- `docs/architecture_step1.md` — спецификация архитектуры, навигации и JSON-контрактов.

## Быстрый старт

### 1. Docker Compose (API + Worker + Redis + PostgreSQL)
```bash
docker compose up --build api redis postgres
# Отдельно собрать изолированный образ рендерера:
docker compose --profile build-renderer build renderer-image
```

### 2. Локальный запуск Backend и тестов
```bash
uvicorn backend.app.main:app --reload --port 8000
python3 -m unittest discover -s backend/tests -v
```

### 3. Flutter мобильное приложение
```bash
cd mobile_app
flutter pub get
flutter analyze
flutter test
# Указать URL бэкенда (по умолчанию http://127.0.0.1:8000):
flutter run --dart-define=MANIM_API_URL=http://10.0.2.2:8000
```
