# ManimPocket Backend (`backend/`)

> **Статус:** Шаг 1 — архитектурный скелет. Реализация сервисов FastAPI, Celery-воркеров, AST-фильтра и TTS-оркестрации запланирована на Шаг 2+.

## Назначение директорий

- `app/api/v1/` — REST-эндпоинты (`/auth`, `/renders`, `/audio`, `/tts`, `/lessons`, `/copilot`) и WebSocket `/ws/renders/{job_id}`.
- `app/core/` — конфигурация окружения, JWT, Redis/PostgreSQL сессии, rate-limiting и FCM-клиент.
- `app/models/` — ORM-модели SQLAlchemy (`User`, `Lesson`, `LessonProgress`, `Project`, `RenderJob`, `AudioAsset`).
- `app/schemas/` — Pydantic v2 DTO (запросы/ответы API и события WebSocket).
- `app/security/` — строгий AST-валидатор пользовательского Python-кода (allowlist импортов `manim`, `manim_voiceover`, `numpy`, `math`; запрет `os`, `sys`, `subprocess`, `socket`, `open`, `__import__`, `eval`, `exec`).
- `app/services/` — хэширование SHA-256 `(code + audio_params + preset)`, pre-stage генерация TTS, валидация аудио (mime/длительность <= 120с/размер <= 15 МБ), загрузка в S3/R2.
- `app/workers/` — задачи Celery (`render_scene_task`, `synthesize_voice_task`, `cleanup_expired_assets_task`).
- `tests/` — юнит- и интеграционные тесты AST-фильтра, кэша и API-контрактов.
