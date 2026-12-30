"""Celery worker tasks and two-phase render pipeline execution helpers."""

from __future__ import annotations

import subprocess
from collections.abc import Callable
from pathlib import Path
from typing import Any, TypeVar

from backend.app.security.ast_validator import validate_manim_source
from renderer.pipeline.render_worker import (
    RenderJobConfig,
    plan_render_execution,
    write_audio_manifest,
)

F = TypeVar("F", bound=Callable[..., Any])

try:
    from celery import Celery  # type: ignore[import-not-found]

    celery_app = Celery(
        "manimpocket_worker",
        broker="redis://redis:6379/0",
        backend="redis://redis:6379/1",
    )

    def _task_decorator(name: str) -> Callable[[F], F]:
        return celery_app.task(name=name)  # type: ignore[no-any-return]

except ImportError:
    celery_app = None

    def _task_decorator(name: str) -> Callable[[F], F]:
        def _wrap(fn: F) -> F:
            setattr(fn, "task_name", name)
            return fn

        return _wrap


def build_fcm_push_payload(
    *,
    job_id: str,
    video_url: str,
    status: str = "completed",
    title: str = "ManimPocket: рендер готов",
    body: str = "Видео со звуком и субтитрами готово к просмотру и экспорту.",
) -> dict[str, Any]:
    """Build Firebase Cloud Messaging notification + data deep-link payload."""
    return {
        "notification": {"title": title, "body": body},
        "data": {
            "job_id": job_id,
            "status": status,
            "video_url": video_url,
            "deep_link": f"manimpocket://playground?job_id={job_id}",
        },
    }


def execute_render_pipeline(
    *,
    job_id: str,
    config: RenderJobConfig,
    work_dir: Path,
    dry_run: bool = True,
) -> dict[str, Any]:
    """Run AST check -> Phase 1 manifest/SRT -> Phase 2 Docker -> Phase 3 FFmpeg mix.

    When `dry_run=True`, writes the scene and audio manifest without spawning
    Docker/FFmpeg subprocesses so CI and local unit tests remain deterministic.
    """
    validation = validate_manim_source(config.code)
    if not validation.is_safe:
        return {
            "job_id": job_id,
            "status": "error",
            "stage": "validating_ast",
            "errors": validation.errors,
        }

    input_dir = work_dir / "input"
    output_dir = work_dir / "output"
    input_dir.mkdir(parents=True, exist_ok=True)
    output_dir.mkdir(parents=True, exist_ok=True)

    scene_path = input_dir / "scene.py"
    scene_path.write_text(config.code, encoding="utf-8")

    # Estimate per-segment durations when TTS audio has not been pre-synthesized yet
    manifest_segments: list[tuple[str, str, float]] = []
    for seg in validation.voiceover_segments:
        words = max(1, len(seg.text.split()))
        est_duration = round(max(1.8, (1.4 + words * 0.42) / max(0.8, config.speech_rate)), 2)
        manifest_segments.append((seg.text, f"seg_{seg.index}.wav", est_duration))

    manifest_path, srt_path = write_audio_manifest(
        output_dir=input_dir,
        segments=manifest_segments,
    )

    plan = plan_render_execution(config, work_dir)
    if not dry_run:
        subprocess.run(
            plan["docker_cmd"],  # type: ignore[arg-type]
            check=True,
            timeout=config.timeout_seconds,
        )
        subprocess.run(
            plan["ffmpeg_cmd"],  # type: ignore[arg-type]
            check=True,
            timeout=config.timeout_seconds,
        )

    video_url = f"https://cdn.manimpocket.dev/renders/{job_id}.mp4"
    srt_url = f"https://cdn.manimpocket.dev/renders/{job_id}.srt"
    return {
        "job_id": job_id,
        "status": "completed",
        "dry_run": dry_run,
        "cache_key": plan["cache_key"],
        "scene_path": str(scene_path),
        "manifest_path": str(manifest_path),
        "srt_path": str(srt_path),
        "video_url": video_url,
        "srt_url": srt_url,
        "docker_cmd": plan["docker_cmd"],
        "ffmpeg_cmd": plan["ffmpeg_cmd"],
        "fcm_payload": build_fcm_push_payload(job_id=job_id, video_url=video_url),
    }


@_task_decorator("manimpocket.render_scene_task")
def render_scene_task(job_id: str, config_dict: dict[str, Any], work_dir: str) -> dict[str, Any]:
    config = RenderJobConfig(**config_dict)
    return execute_render_pipeline(
        job_id=job_id,
        config=config,
        work_dir=Path(work_dir),
        dry_run=False,
    )
