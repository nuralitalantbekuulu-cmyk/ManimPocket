"""Video aspect ratio and quality presets for ManimPocket cloud renderer."""

from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True)
class VideoPreset:
    aspect_ratio: str
    quality: str
    width: int
    height: int
    fps: int
    output_format: str
    manim_frame_width: float
    manim_frame_height: float
    subtitle_margin_v: int


_BASE_DIMENSIONS: dict[tuple[str, str], tuple[int, int, int]] = {
    # (aspect_ratio, quality) -> (width, height, fps)
    ("16:9", "draft_480p"): (854, 480, 15),
    ("16:9", "hd_720p"): (1280, 720, 30),
    ("16:9", "fhd_1080p"): (1920, 1080, 60),
    ("9:16", "draft_480p"): (480, 854, 15),
    ("9:16", "hd_720p"): (720, 1280, 30),
    ("9:16", "fhd_1080p"): (1080, 1920, 60),
    ("1:1", "draft_480p"): (480, 480, 15),
    ("1:1", "hd_720p"): (720, 720, 30),
    ("1:1", "fhd_1080p"): (1080, 1080, 60),
}

_FRAME_SIZES: dict[str, tuple[float, float, int]] = {
    # aspect_ratio -> (manim_frame_width, manim_frame_height, subtitle_margin_v)
    "16:9": (14.222, 8.0, 42),
    "9:16": (8.0, 14.222, 190),  # safe zone above Reels/TikTok/Shorts UI controls
    "1:1": (9.0, 9.0, 56),
}


def resolve_video_preset(
    aspect_ratio: str = "9:16",
    quality: str = "hd_720p",
    output_format: str = "mp4",
) -> VideoPreset:
    if aspect_ratio not in _FRAME_SIZES:
        raise ValueError(f"Unsupported aspect_ratio: {aspect_ratio}")

    lookup_quality = "draft_480p" if quality in {"gif", "png"} else quality
    if (aspect_ratio, lookup_quality) not in _BASE_DIMENSIONS:
        raise ValueError(f"Unsupported quality preset: {quality}")

    width, height, fps = _BASE_DIMENSIONS[(aspect_ratio, lookup_quality)]
    frame_w, frame_h, margin_v = _FRAME_SIZES[aspect_ratio]

    return VideoPreset(
        aspect_ratio=aspect_ratio,
        quality=quality,
        width=width,
        height=height,
        fps=fps,
        output_format=output_format,
        manim_frame_width=frame_w,
        manim_frame_height=frame_h,
        subtitle_margin_v=margin_v,
    )
