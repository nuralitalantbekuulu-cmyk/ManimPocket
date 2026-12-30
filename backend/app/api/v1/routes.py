"""FastAPI v1 routes and WebSocket progress endpoint for ManimPocket."""

from __future__ import annotations

import asyncio
import re
import uuid
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

from fastapi import (
    APIRouter,
    HTTPException,
    Query,
    Request,
    WebSocket,
    WebSocketDisconnect,
    status,
)

from backend.app.core.rate_limit import SlidingWindowRateLimiter
from backend.app.schemas.api_models import (
    AudioUploadResponse,
    CopilotFixRequest,
    CopilotFixResponse,
    CopilotGenerateRequest,
    CopilotGenerateResponse,
    RenderCreateRequest,
    RenderCreateResponse,
    TtsVoiceDTO,
    TtsVoicesResponse,
    VoiceoverSegmentDTO,
)
from backend.app.security.ast_validator import (
    FORBIDDEN_IMPORTS,
    validate_manim_source,
)
from renderer.pipeline.render_worker import (
    RenderJobConfig,
    compute_render_cache_key,
    plan_render_execution,
)
from renderer.tts_adapters.edge_tts_adapter import EdgeTTSAdapter


MAX_AUDIO_UPLOAD_BYTES = 15 * 1024 * 1024  # 15 MB
ALLOWED_AUDIO_MIME_TYPES: frozenset[str] = frozenset(
    {
        "audio/m4a",
        "audio/mp4",
        "audio/wav",
        "audio/x-wav",
        "audio/ogg",
        "audio/webm",
        "audio/mpeg",
    }
)

render_rate_limiter = SlidingWindowRateLimiter(max_requests=15, window_seconds=60.0)
copilot_rate_limiter = SlidingWindowRateLimiter(max_requests=20, window_seconds=60.0)


@dataclass
class InMemoryRenderStore:
    """MVP stand-in for Redis SHA-256 cache + PostgreSQL job table."""

    jobs: dict[str, dict[str, Any]] = field(default_factory=dict)
    cache_index: dict[str, str] = field(default_factory=dict)

    def clear(self) -> None:
        self.jobs.clear()
        self.cache_index.clear()
        render_rate_limiter.reset()
        copilot_rate_limiter.reset()


store = InMemoryRenderStore()
tts_adapter = EdgeTTSAdapter()
router = APIRouter(prefix="/api/v1", tags=["manimpocket"])


def _client_key(request: Request | None) -> str:
    if request is not None and request.client is not None:
        return request.client.host
    return "local"


@router.get("/tts/voices", response_model=TtsVoicesResponse)
async def list_tts_voices(
    lang: str | None = Query(default=None, description="Language prefix: ru, en, ky, tr"),
) -> TtsVoicesResponse:
    voices = tts_adapter.list_voices(lang_prefix=lang)
    return TtsVoicesResponse(
        voices=[
            TtsVoiceDTO(
                id=v.id,
                provider=v.provider,
                display_name=v.display_name,
                lang=v.lang,
                gender=v.gender,
            )
            for v in voices
        ]
    )


def validate_and_register_audio_upload(
    *,
    filename: str,
    content_type: str,
    size_bytes: int,
) -> AudioUploadResponse:
    """Validate uploaded microphone recording limits before FFmpeg loudnorm."""
    if content_type not in ALLOWED_AUDIO_MIME_TYPES:
        raise HTTPException(
            status_code=status.HTTP_415_UNSUPPORTED_MEDIA_TYPE,
            detail=f"Неподдерживаемый аудиоформат: {content_type}.",
        )
    if size_bytes <= 0 or size_bytes > MAX_AUDIO_UPLOAD_BYTES:
        raise HTTPException(
            status_code=status.HTTP_413_CONTENT_TOO_LARGE,
            detail="Размер аудиофайла должен быть от 1 байта до 15 МБ.",
        )
    audio_id = f"aud_{uuid.uuid4().hex[:12]}"
    return AudioUploadResponse(
        audio_id=audio_id,
        filename=filename,
        content_type=content_type,
        size_bytes=size_bytes,
    )


@router.post("/audio/validate", response_model=AudioUploadResponse, status_code=status.HTTP_201_CREATED)
async def validate_audio_metadata(
    filename: str,
    content_type: str,
    size_bytes: int,
) -> AudioUploadResponse:
    return validate_and_register_audio_upload(
        filename=filename,
        content_type=content_type,
        size_bytes=size_bytes,
    )


@router.post("/renders", response_model=RenderCreateResponse, status_code=status.HTTP_202_ACCEPTED)
async def create_render_job(
    payload: RenderCreateRequest,
    request: Request,
) -> RenderCreateResponse:
    render_rate_limiter.check(_client_key(request))
    # 1. Strict AST validation BEFORE queuing any code
    validation = validate_manim_source(payload.code)
    if not validation.is_safe:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail={
                "code": "AST_VALIDATION_FAILED",
                "errors": validation.errors,
            },
        )

    scene_class = payload.scene_class or validation.scene_classes[0]
    if scene_class not in validation.scene_classes:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"Класс сцены '{scene_class}' не найден в коде.",
        )

    # 2. Compute deterministic SHA-256 key across code + preset + audio config
    job_cfg = RenderJobConfig(
        job_id="pending",
        scene_class=scene_class,
        code=payload.code,
        aspect_ratio=payload.video_preset.aspect_ratio,
        quality=payload.video_preset.quality,
        voice_mode=payload.audio_config.mode,
        tts_voice_id=payload.audio_config.tts_voice_id,
        speech_rate=payload.audio_config.speech_rate,
        bgm_track_id=payload.audio_config.bgm_track_id,
        auto_ducking=payload.audio_config.auto_ducking,
        burn_in_subtitles=payload.audio_config.burn_in_subtitles,
    )
    cache_key = compute_render_cache_key(job_cfg)

    if cache_key in store.cache_index:
        existing_id = store.cache_index[cache_key]
        existing = store.jobs[existing_id]
        return RenderCreateResponse(
            job_id=existing_id,
            cache_key=f"sha256:{cache_key}",
            cache_hit=True,
            status="completed",
            scene_class=scene_class,
            voiceover_count=len(validation.voiceover_segments),
            ws_url=f"/ws/renders/{existing_id}",
            estimated_seconds=0,
            video_url=existing["video_url"],
            srt_url=existing["srt_url"],
        )

    # 3. Create new render job and plan sandbox execution
    job_id = f"rnd_{uuid.uuid4().hex[:12]}"
    plan = plan_render_execution(job_cfg, Path(f"/tmp/manimpocket/{job_id}"))
    video_url = f"https://cdn.manimpocket.dev/renders/{job_id}.mp4"
    srt_url = f"https://cdn.manimpocket.dev/renders/{job_id}.srt"

    store.jobs[job_id] = {
        "job_id": job_id,
        "cache_key": cache_key,
        "scene_class": scene_class,
        "voiceover_count": len(validation.voiceover_segments),
        "status": "queued",
        "video_url": video_url,
        "srt_url": srt_url,
        "plan": {
            "aspect_ratio": payload.video_preset.aspect_ratio,
            "quality": payload.video_preset.quality,
            "timeout_seconds": plan["timeout_seconds"],
        },
    }
    store.cache_index[cache_key] = job_id

    return RenderCreateResponse(
        job_id=job_id,
        cache_key=f"sha256:{cache_key}",
        cache_hit=False,
        status="queued",
        scene_class=scene_class,
        voiceover_count=len(validation.voiceover_segments),
        ws_url=f"/ws/renders/{job_id}",
        estimated_seconds=12 if payload.video_preset.quality == "draft_480p" else 22,
        video_url=video_url,
        srt_url=srt_url,
    )


@router.get("/renders/{job_id}")
async def get_render_status(job_id: str) -> dict[str, Any]:
    job = store.jobs.get(job_id)
    if job is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Render job '{job_id}' not found.",
        )
    return job


@router.websocket("/ws/renders/{job_id}")
async def stream_render_progress(websocket: WebSocket, job_id: str) -> None:
    await websocket.accept()
    job = store.jobs.get(job_id)
    if job is None:
        await websocket.send_json(
            {"event": "error", "code": "JOB_NOT_FOUND", "message": f"Unknown job {job_id}"}
        )
        await websocket.close(code=1008)
        return

    stages = [
        ("validating_ast", 0.15, "AST check passed (no forbidden imports)."),
        ("preparing_audio", 0.40, f"Audio ready ({job['voiceover_count']} segments)."),
        ("rendering_manim", 0.78, f"Manim CE sandbox ({job['plan']['aspect_ratio']})."),
        ("mixing_ffmpeg", 0.94, "FFmpeg sidechaincompress auto-ducking + SRT."),
    ]
    try:
        for stage_name, progress, log_line in stages:
            await websocket.send_json(
                {
                    "event": "stage",
                    "stage": stage_name,
                    "progress": progress,
                    "log": log_line,
                }
            )
            await asyncio.sleep(0.05)

        job["status"] = "completed"
        await websocket.send_json(
            {
                "event": "completed",
                "progress": 1.0,
                "video_url": job["video_url"],
                "srt_url": job["srt_url"],
                "cache_hit": False,
            }
        )
        await websocket.close()
    except WebSocketDisconnect:
        return


def _generate_copilot_scene(prompt: str, aspect_ratio: str) -> tuple[str, str, str]:
    lowered = prompt.lower()
    clean_prompt = prompt.replace('"', "'").strip()
    if any(k in lowered for k in ("пифагор", "pythagor", "треуголь")):
        scene_class = "PythagorasCopilot"
        code = f'''from manim import *
from manim_voiceover import VoiceoverScene


class {scene_class}(VoiceoverScene):
    def construct(self):
        triangle = Polygon([-2, -1.2, 0], [2, -1.2, 0], [-2, 1.5, 0], color="#58C4DD", stroke_width=4.0)
        eq = MathTex(r"a^2 + b^2 = c^2", color="#F7D046", font_size=56)
        eq.next_to(triangle, DOWN, buff=0.6)

        with self.voiceover(text="Построим прямоугольный треугольник ({aspect_ratio}).") as tracker:
            self.play(Create(triangle), run_time=tracker.duration)

        with self.voiceover(text="Сумма квадратов катетов равна квадрату гипотенузы.") as tracker:
            self.play(Write(eq), run_time=tracker.duration)
'''
        explanation = "Сцена теоремы Пифагора с синхронизированной озвучкой."
    elif any(k in lowered for k in ("график", "производ", "sin", "cos", "parabol", "функция", "x^2")):
        scene_class = "GraphCopilot"
        code = f'''from manim import *
from manim_voiceover import VoiceoverScene


class {scene_class}(VoiceoverScene):
    def construct(self):
        axes = Axes(x_range=[-3, 3], y_range=[-1, 9], color="#58C4DD")
        curve = axes.plot(lambda x: x**2, color="#F7D046", stroke_width=4.0)

        with self.voiceover(text="Построим график квадратичной функции.") as tracker:
            self.play(Create(axes), run_time=tracker.duration)

        with self.voiceover(text="Парабола плавно растёт симметрично относительно оси Y.") as tracker:
            self.play(Create(curve), run_time=tracker.duration)
'''
        explanation = "Сцена с координатными осями Axes и графиком функции."
    else:
        scene_class = "CopilotScene"
        code = f'''from manim import *
from manim_voiceover import VoiceoverScene


class {scene_class}(VoiceoverScene):
    def construct(self):
        circle = Circle(radius=1.6, color="#58C4DD", stroke_width=4.0)
        label = MathTex(r"f(x)", color="#F7D046", font_size=54)

        with self.voiceover(text="Разберём тему: {clean_prompt}.") as tracker:
            self.play(Create(circle), run_time=tracker.duration)

        with self.voiceover(text="Закрепим ключевой образ формулой на экране.") as tracker:
            self.play(Write(label), run_time=tracker.duration)
'''
        explanation = "Сгенерирована базовая сцена Manim с блоками VoiceoverScene."
    return scene_class, code, explanation


def _balance_mathtex_braces(source: str) -> tuple[str, bool]:
    changed = False

    def _fix_match(match: re.Match[str]) -> str:
        nonlocal changed
        prefix, body, suffix = match.group(1), match.group(2), match.group(3)
        balance = body.count("{") - body.count("}")
        if balance > 0:
            changed = True
            return f"{prefix}{body}{'}' * balance}{suffix}"
        if balance < 0:
            changed = True
            return f"{'{' * (-balance)}{prefix}{body}{suffix}"
        return match.group(0)

    fixed = re.sub(r'(MathTex\(r?")([^"]*)("\))', _fix_match, source)
    return fixed, changed


@router.post("/copilot/generate", response_model=CopilotGenerateResponse)
async def copilot_generate_scene(
    payload: CopilotGenerateRequest,
    request: Request,
) -> CopilotGenerateResponse:
    copilot_rate_limiter.check(_client_key(request))
    scene_class, code, explanation = _generate_copilot_scene(
        payload.prompt,
        payload.aspect_ratio,
    )
    validation = validate_manim_source(code)
    segments = [
        VoiceoverSegmentDTO(index=s.index, text=s.text)
        for s in validation.voiceover_segments
    ]
    return CopilotGenerateResponse(
        scene_class=scene_class,
        code=code,
        segments=segments,
        explanation=explanation,
    )


@router.post("/copilot/fix-error", response_model=CopilotFixResponse)
async def copilot_fix_error(
    payload: CopilotFixRequest,
    request: Request,
) -> CopilotFixResponse:
    copilot_rate_limiter.check(_client_key(request))
    actions: list[str] = []
    fixed_lines: list[str] = []

    for line in payload.code.splitlines():
        stripped = line.strip()
        import_match = re.match(r"^(?:import\s+(\w+)|from\s+(\w+)\b)", stripped)
        if import_match:
            root_mod = import_match.group(1) or import_match.group(2)
            if root_mod in FORBIDDEN_IMPORTS:
                actions.append(f"Удалён запрещённый импорт '{root_mod}'")
                continue
        if re.search(r"\b(open|eval|exec)\s*\(", stripped):
            actions.append("Удалён небезопасный вызов (open/eval/exec)")
            continue
        fixed_lines.append(line)

    fixed_code = "\n".join(fixed_lines)
    fixed_code, braced = _balance_mathtex_braces(fixed_code)
    if braced:
        actions.append("Сбалансированы фигурные скобки LaTeX в MathTex")

    if "from manim import" not in fixed_code:
        fixed_code = "from manim import *\nfrom manim_voiceover import VoiceoverScene\n\n" + fixed_code
        actions.append("Добавлены обязательные импорты manim/manim_voiceover")

    validation = validate_manim_source(fixed_code)
    if not validation.is_safe and not validation.scene_classes:
        scene_class, fallback_code, _ = _generate_copilot_scene(
            "Восстановленная сцена",
            "9:16",
        )
        fixed_code = fallback_code
        actions.append(f"Создан безопасный шаблон {scene_class}")
        validation = validate_manim_source(fixed_code)

    summary = "; ".join(actions) if actions else "Проверен код сцены — критичных проблем не найдено."
    return CopilotFixResponse(
        fixed_code=fixed_code,
        summary=summary,
        is_valid=validation.is_safe,
    )

