# ManimPocket Cloud Renderer (`renderer/`)

> **Статус:** Шаг 1 — архитектурный скелет. Реализация Dockerfile на базе `manimcommunity/manim`, `manim-voiceover`, Edge-TTS и FFmpeg auto-ducking запланирована на Шаг 2.

## Двухфазная изолированная архитектура (Air-Gapped Sandbox)

Чтобы совместить облачный AI-TTS (требует сеть) с жесткой изоляцией пользовательского кода (`--network=none`), рендер разделён на 2 фазы:

1. **Фаза 1 (Host/TTS Pre-stage, с контролем доступа):**
   - Парсинг блоков `with self.voiceover(text="...")` (через AST без выполнения кода).
   - Генерация дорожек через адаптер TTS (`Edge-TTS` / `OpenAI` / `ElevenLabs` / `Silero`) или загрузка пользовательских записей с микрофона.
   - Нормализация речи (`ffmpeg -af afftdn,loudnorm=I=-16:TP=-1.5:LRA=11`) и сохранение `.wav` + карты длительностей + `.srt`.
2. **Фаза 2 (Isolated Docker Sandbox, `--network=none`):**
   - Монтируется read-only директория со скриптом и предсгенерированным аудио.
   - Лимиты: `cpus=2`, `memory=2g`, `pids-limit=128`, таймаут `45s`, non-root пользователь.
   - `manim-voiceover` использует локальный `CachedAudioService` (подставляет готовые `.wav` без сетевых вызовов) и синхронизирует `run_time=tracker.duration`.
   - Пост-обработка FFmpeg: auto-ducking фоновой музыки (`sidechaincompress`), наложение SFX, вшивание субтитров (`.srt` -> ASS для `9:16` Reels/Shorts/TikTok), кодирование `H.264 + AAC`.

## Назначение директорий

- `docker/` — `Dockerfile.renderer`, `seccomp_profile.json`, entrypoint без root.
- `pipeline/` — раннер сцены, `CachedAudioService`, экспорт `.srt` и метаданных.
- `tts_adapters/` — единый интерфейс `BaseTTSAdapter` (`edge_tts.py`, `openai_tts.py`, `elevenlabs_tts.py`, `silero_tts.py`).
- `ffmpeg/` — пайплайны `loudnorm`, `afftdn`, `sidechaincompress` (auto-ducking), `ass/srt` burn-in.
- `presets/` — профили разрешения и безопасных зон (`16:9`, `9:16`, `1:1`, `draft_480p`, `hd_720p`, `fhd_1080p`, `gif`, `png`).
