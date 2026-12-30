"""Two-phase render job orchestrator for ManimPocket cloud worker."""

from __future__ import annotations

import hashlib
import json
from dataclasses import dataclass
from pathlib import Path

from renderer.ffmpeg.audio_pipeline import (
    TimedSubtitle,
    build_final_mix_command,
    build_srt_content,
)
from renderer.pipeline.cached_audio_service import hash_voiceover_text
from renderer.presets.video_presets import VideoPreset, resolve_video_preset


SANDBOX_IMAGE = "manimpocket/renderer:0.1"


@dataclass(frozen=True)
class RenderJobConfig:
    job_id: str
    scene_class: str
    code: str
    aspect_ratio: str = "9:16"
    quality: str = "hd_720p"
    voice_mode: str = "ai_tts"
    tts_voice_id: str = "ru-RU-DmitryNeural"
    speech_rate: float = 1.0
    bgm_track_id: str | None = "3b1b_ambient_piano"
    auto_ducking: bool = True
    burn_in_subtitles: bool = True
    timeout_seconds: int = 45


def compute_render_cache_key(config: RenderJobConfig) -> str:
    """Compute SHA-256 cache key across code, video preset, and audio params."""
    payload = json.dumps(
        {
            "code": config.code.strip(),
            "scene_class": config.scene_class,
            "aspect_ratio": config.aspect_ratio,
            "quality": config.quality,
            "voice_mode": config.voice_mode,
            "tts_voice_id": config.tts_voice_id,
            "speech_rate": round(config.speech_rate, 2),
            "bgm_track_id": config.bgm_track_id,
            "auto_ducking": config.auto_ducking,
            "burn_in_subtitles": config.burn_in_subtitles,
        },
        sort_keys=True,
        ensure_ascii=False,
    )
    return hashlib.sha256(payload.encode("utf-8")).hexdigest()


def build_docker_sandbox_command(
    *,
    job_dir: Path,
    scene_file: str,
    scene_class: str,
    preset: VideoPreset,
    image: str = SANDBOX_IMAGE,
) -> list[str]:
    """Construct locked-down Docker CLI command with --network=none and strict quotas."""
    return [
        "docker",
        "run",
        "--rm",
        "--network=none",
        "--read-only",
        "--tmpfs",
        "/tmp:rw,noexec,nosuid,size=256m",
        "--cpus=2",
        "--memory=2g",
        "--pids-limit=128",
        "--security-opt",
        "no-new-privileges",
        "--user",
        "1000:1000",
        "-v",
        f"{job_dir / 'input'}:/workspace/input:ro",
        "-v",
        f"{job_dir / 'output'}:/workspace/output:rw",
        image,
        "manim",
        "render",
        f"/workspace/input/{scene_file}",
        scene_class,
        f"--resolution={preset.width},{preset.height}",
        f"--fps={preset.fps}",
        "--media_dir=/workspace/output",
        "--disable_caching",
    ]


def write_audio_manifest(
    *,
    output_dir: Path,
    segments: list[tuple[str, str, float]],
) -> tuple[Path, Path]:
    """Write audio_manifest.json + synced .srt file for Phase 2 air-gapped render.

    Each item in `segments` is `(text, filename, duration_sec)`.
    """
    output_dir.mkdir(parents=True, exist_ok=True)
    entries: dict[str, dict[str, object]] = {}
    subtitles: list[TimedSubtitle] = []
    cursor = 0.0

    for idx, (text, filename, duration_sec) in enumerate(segments, start=1):
        key = hash_voiceover_text(text)
        entries[key] = {
            "filename": filename,
            "duration_sec": duration_sec,
            "text": text,
        }
        subtitles.append(
            TimedSubtitle(
                index=idx,
                start_sec=cursor,
                end_sec=cursor + duration_sec,
                text=text,
            )
        )
        cursor += duration_sec

    manifest_path = output_dir / "audio_manifest.json"
    manifest_path.write_text(
        json.dumps({"entries": entries}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )

    srt_path = output_dir / "subtitles.srt"
    srt_path.write_text(build_srt_content(subtitles), encoding="utf-8")
    return manifest_path, srt_path


def plan_render_execution(config: RenderJobConfig, job_dir: Path) -> dict[str, object]:
    """Return full execution plan (cache key, preset, docker command, ffmpeg command)."""
    preset = resolve_video_preset(config.aspect_ratio, config.quality)
    cache_key = compute_render_cache_key(config)
    docker_cmd = build_docker_sandbox_command(
        job_dir=job_dir,
        scene_file="scene.py",
        scene_class=config.scene_class,
        preset=preset,
    )
    ffmpeg_cmd = build_final_mix_command(
        video_path=job_dir / "output" / "raw.mp4",
        voice_path=job_dir / "input" / "voice_combined.wav",
        output_path=job_dir / "output" / "final.mp4",
        bgm_path=(job_dir / "input" / "bgm.mp3") if config.bgm_track_id else None,
        auto_ducking=config.auto_ducking,
        srt_path=(job_dir / "input" / "subtitles.srt") if config.burn_in_subtitles else None,
        subtitle_margin_v=preset.subtitle_margin_v,
    )
    return {
        "cache_key": cache_key,
        "preset": preset,
        "docker_cmd": docker_cmd,
        "ffmpeg_cmd": ffmpeg_cmd,
        "timeout_seconds": config.timeout_seconds,
    }
