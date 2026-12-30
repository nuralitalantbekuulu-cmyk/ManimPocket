# ManimPocket — Архитектура и контракты (Шаг 1)

## 1. Подтверждение стека и нейминг

- **Основное название:** **ManimPocket** (подчеркивает «карманный» формат создания математических анимаций со смартфона).
- **Альтернативы:**
  - **ManimFlow** — акцент на плавной связке «код → голос → анимация → видео».
  - **ManimCast** — акцент на видео-объяснениях и озвучке (voiceover / screencast).
- **Подтверждённый стек:**
  - **Mobile:** Flutter 3.x (Dart 3.x), Clean Architecture (feature-first), **Riverpod** (`NotifierProvider`), **GoRouter** (`StatefulShellRoute.indexedStack`). Целевые пакеты MVP/Production: `re_editor` / `flutter_code_editor`, `media_kit` / `video_player` + `chewie`, `record`, `just_audio`, `flutter_math_fork`, `drift` (SQLite).
    > **Примечание по Flutter 3.50 (окружение сборки):** `package:flutter/material.dart` помечен как deprecated в пользу `package:material_ui/material_ui.dart` (на Flutter <3.47 используется `flutter/material.dart`).
  - **Backend:** FastAPI + JWT + WebSockets (`/ws/renders/{job_id}`) + Celery + Redis (очередь и SHA-256 кэш) + PostgreSQL + S3 / Cloudflare R2 + FCM (push при фоновом рендере).
  - **Renderer:** `manimcommunity/manim` + `manim-voiceover` + FFmpeg + модульный слой TTS (`Edge-TTS`, `OpenAI TTS`, `ElevenLabs`, `Silero/Piper`).

## 2. Структура монорепозитория

```text
manim_pocket/
├── docs/
│   └── architecture_step1.md
├── mobile_app/                              # Flutter 3.x (iOS / Android / Web)
│   ├── pubspec.yaml
│   ├── lib/
│   │   ├── main.dart                        # ProviderScope + ManimPocketApp
│   │   ├── core/
│   │   │   ├── theme/manim_theme.dart       # Палитра 3Blue1Brown (#0D1117, #161B22, #58C4DD, #F7D046, #83C167, #FF6B6B)
│   │   │   ├── router/app_router.dart       # GoRouter + Bottom Navigation Shell
│   │   │   └── i18n/                        # (Шаг 2+) RU / EN / KY
│   │   └── features/
│   │       ├── learn/                       # (Шаг 2) Микро-уроки, Fill-in-the-blank, Code Blocks, Live Challenge
│   │       ├── playground/                  # (Шаг 1 — реализован базовый экран)
│   │       │   ├── domain/playground_models.dart
│   │       │   └── presentation/
│   │       │       ├── providers/playground_notifier.dart
│   │       │       ├── widgets/manim_code_editor.dart
│   │       │       └── screens/pocket_playground_screen.dart
│   │       ├── templates/                   # (Шаг 2+) Галерея шаблонов с озвучкой
│   │       └── profile/                     # (Шаг 2+) Streak, оффлайн-пакеты, облачные проекты
│   └── test/widget_test.dart
├── backend/                                 # FastAPI + Celery + Redis (скелет под Шаг 2+)
│   ├── README.md
│   ├── app/
│   │   ├── api/v1/
│   │   ├── core/
│   │   ├── models/
│   │   ├── schemas/
│   │   ├── security/
│   │   ├── services/
│   │   └── workers/
│   └── tests/
└── renderer/                                # Docker sandbox: manim-voiceover + FFmpeg (скелет под Шаг 2)
    ├── README.md
    ├── docker/
    ├── pipeline/
    ├── tts_adapters/
    ├── ffmpeg/
    └── presets/
```

## 3. Навигационная карта экранов

```mermaid
flowchart TD
    Root["StatefulShellRoute (Bottom Navigation)"]
    Root --> Learn["/learn — Уроки (Микро-уроки + Аудио)"]
    Root --> Playground["/playground — Песочница (Pocket Playground)"]
    Root --> Templates["/templates — Шаблоны (Математика / Физика / Алгоритмы)"]
    Root --> Profile["/profile — Профиль (Streak / Оффлайн / Проекты)"]

    Learn --> LessonDetail["Экран урока (LaTeX + Аудио-плеер + Упражнение)"]
    LessonDetail -->|"Live Challenge"| Playground

    Templates -->|"Открыть и изменить"| Playground

    Playground --> TabCode["Вкладка: Код + Accessory Bar"]
    Playground --> TabVoice["Вкладка: Озвучка (TTS / Микрофон)"]
    Playground --> TabParams["Вкладка: Параметры (Visual Tweaker + Форматы)"]

    TabVoice --> VoiceModal["Модальный лист: Студия озвучки (Waveform, Ducking, SFX, SRT)"]
    Playground --> CopilotModal["Модальный лист: AI Copilot (Voice-to-Manim / 1-Tap Error Fix)"]
    Playground --> ExportModal["Модальный лист: Экспорт и Share (Gallery / TG / WA / Reels)"]
```

## 4. REST API и WebSocket-контракты

### 4.1 Загрузка пользовательской записи голоса
`POST /api/v1/audio/upload` (`multipart/form-data`, JWT)
- Лимиты: форматы `audio/m4a`, `audio/wav`, `audio/ogg`, `audio/webm`; длительность ≤ `120` сек; размер ≤ `15` МБ.
- Обработка: сервер прогоняет `ffprobe` (проверка длительности), `ffmpeg` (`afftdn` + `loudnorm`).

**Ответ `201 Created`:**
```json
{
  "audio_id": "aud_01JH8X...",
  "segment_index": 0,
  "duration_sec": 4.62,
  "sample_rate": 48000,
  "normalized_loudness_lufs": -16.0,
  "waveform_peaks": [0.18, 0.42, 0.78, 0.65, 0.31, 0.54],
  "url": "https://cdn.manimpocket.dev/audio/aud_01JH8X.wav"
}
```

### 4.2 Каталог голосов TTS и фоновой музыки
`GET /api/v1/tts/voices?lang=ru`

**Ответ `200 OK`:**
```json
{
  "voices": [
    {
      "id": "ru-RU-DmitryNeural",
      "provider": "edge_tts",
      "display_name": "Дмитрий (Edge-TTS)",
      "lang": "ru-RU",
      "gender": "male",
      "styles": ["neutral", "friendly", "academic"],
      "tier": "free",
      "preview_url": "https://cdn.manimpocket.dev/tts-previews/ru-dmitry.mp3"
    },
    {
      "id": "ky-KG-NurlanNeural",
      "provider": "edge_tts",
      "display_name": "Нурлан (Edge-TTS)",
      "lang": "ky-KG",
      "gender": "male",
      "styles": ["neutral"],
      "tier": "free",
      "preview_url": "https://cdn.manimpocket.dev/tts-previews/ky-nurlan.mp3"
    }
  ]
}
```

### 4.3 Создание задачи облачного рендеринга (с SHA-256 кэшем)
`POST /api/v1/renders` (JWT, rate-limit: 10 req/min на free-тарифе)

**Запрос:**
```json
{
  "project_id": "prj_pythagoras_01",
  "scene_class": "PythagorasPocket",
  "code": "from manim import *\nfrom manim_voiceover import VoiceoverScene\n...",
  "video_preset": {
    "aspect_ratio": "9:16",
    "quality": "hd_720p",
    "fps": 30,
    "format": "mp4"
  },
  "audio_config": {
    "mode": "ai_tts",
    "tts_voice_id": "ru-RU-DmitryNeural",
    "tts_provider": "edge_tts",
    "speech_rate": 1.0,
    "intonation": "friendly_3b1b",
    "segments": [
      { "index": 0, "text": "Посмотрим на теорему Пифагора...", "audio_id": null },
      { "index": 1, "text": "Сумма квадратов катетов...", "audio_id": "aud_01JH8X..." }
    ],
    "bgm_track_id": "3b1b_ambient_piano",
    "bgm_volume_db": -18.0,
    "auto_ducking": true,
    "sfx_events": ["formula_appear", "transform_whoosh"],
    "burn_in_subtitles": true,
    "export_srt": true
  },
  "fcm_token": "eXyz..."
}
```

**Ответ `202 Accepted` (или `200 OK` при попадании в SHA-256 кэш):**
```json
{
  "job_id": "rnd_9c8f1b...",
  "cache_key": "sha256:4a92d0c7e...",
  "cache_hit": false,
  "status": "queued",
  "ws_url": "wss://api.manimpocket.dev/ws/renders/rnd_9c8f1b...",
  "estimated_seconds": 14
}
```

### 4.4 WebSocket-события прогресса в реальном времени
`WSS /ws/renders/{job_id}` (с JWT в subprotocol/query)

```json
{ "event": "stage", "stage": "validating_ast", "progress": 0.12, "log": "AST check passed (no forbidden imports)." }
{ "event": "stage", "stage": "preparing_audio", "progress": 0.34, "log": "TTS synthesized (2 segments, 8.4s total)." }
{ "event": "stage", "stage": "rendering_manim", "progress": 0.72, "log": "Manim CE 0.19: Animation 2/3 [1080x1920 30fps]" }
{ "event": "stage", "stage": "mixing_ffmpeg", "progress": 0.91, "log": "FFmpeg: sidechaincompress auto-ducking + SRT burn-in." }
{
  "event": "completed",
  "progress": 1.0,
  "video_url": "https://cdn.manimpocket.dev/renders/rnd_9c8f1b.mp4",
  "srt_url": "https://cdn.manimpocket.dev/renders/rnd_9c8f1b.srt",
  "duration_sec": 8.42,
  "size_bytes": 2841200,
  "cache_hit": false
}
```

**Событие ошибки (для 1-Tap AI Copilot Fix):**
```json
{
  "event": "error",
  "stage": "rendering_manim",
  "code": "LATEX_COMPILE_ERROR",
  "message": "Missing } inserted in MathTex(r\"a^2 + b^2 = c^2\")",
  "line": 14,
  "traceback_excerpt": "ValueError: latex error converting to dvi...",
  "suggested_fix_available": true
}
```

### 4.5 Фоновая доставка через FCM Push
Если клиент свернул приложение и WebSocket закрылся, Celery-воркер по завершении рендера отправляет data+notification push через Firebase Cloud Messaging с `job_id`, `status: "completed"` и deep link `manimpocket://playground?job_id=rnd_9c8f1b...`.
