"""FFmpeg audio processing, sidechain auto-ducking, and SRT subtitle helpers."""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path


@dataclass(frozen=True)
class TimedSubtitle:
    index: int
    start_sec: float
    end_sec: float
    text: str


def format_srt_timestamp(seconds: float) -> str:
    """Format float seconds into SRT timestamp `HH:MM:SS,mmm`."""
    safe = max(0.0, seconds)
    total_ms = round(safe * 1000)
    hours, rem = divmod(total_ms, 3_600_000)
    minutes, rem = divmod(rem, 60_000)
    secs, ms = divmod(rem, 1000)
    return f"{hours:02d}:{minutes:02d}:{secs:02d},{ms:03d}"


def build_srt_content(subtitles: list[TimedSubtitle]) -> str:
    """Build valid UTF-8 SRT subtitle file text from timed voiceover segments."""
    blocks: list[str] = []
    for item in subtitles:
        start = format_srt_timestamp(item.start_sec)
        end = format_srt_timestamp(max(item.start_sec + 0.1, item.end_sec))
        clean_text = item.text.replace("\n", " ").strip()
        blocks.append(f"{item.index}\n{start} --> {end}\n{clean_text}")
    return "\n\n".join(blocks) + ("\n" if blocks else "")


def build_normalize_voice_command(input_audio: Path, output_wav: Path) -> list[str]:
    """Noise reduction (afftdn) + broadcast loudness normalization (-16 LUFS)."""
    return [
        "ffmpeg",
        "-y",
        "-i",
        str(input_audio),
        "-af",
        "afftdn=nf=-25,loudnorm=I=-16:TP=-1.5:LRA=11",
        "-ar",
        "48000",
        "-ac",
        "1",
        str(output_wav),
    ]


def build_final_mix_command(
    *,
    video_path: Path,
    voice_path: Path,
    output_path: Path,
    bgm_path: Path | None = None,
    bgm_volume_db: float = -18.0,
    auto_ducking: bool = True,
    srt_path: Path | None = None,
    subtitle_margin_v: int = 190,
) -> list[str]:
    """Build FFmpeg command for H.264+AAC final export with auto-ducking & SRT burn-in."""
    cmd = ["ffmpeg", "-y", "-i", str(video_path), "-i", str(voice_path)]

    filter_parts: list[str] = []
    audio_map = "1:a"

    if bgm_path is not None:
        cmd.extend(["-stream_loop", "-1", "-i", str(bgm_path)])
        if auto_ducking:
            filter_parts.append(
                f"[2:a]volume={bgm_volume_db}dB[bgm];"
                "[bgm][1:a]sidechaincompress=threshold=0.02:ratio=8:attack=25:release=350[ducked];"
                "[1:a][ducked]amix=inputs=2:duration=first:dropout_transition=2[aout]"
            )
        else:
            filter_parts.append(
                f"[2:a]volume={bgm_volume_db}dB[bgm];"
                "[1:a][bgm]amix=inputs=2:duration=first:dropout_transition=2[aout]"
            )
        audio_map = "[aout]"

    video_map = "0:v"
    if srt_path is not None:
        escaped_srt = str(srt_path).replace("\\", "/").replace(":", "\\:")
        style = (
            f"FontName=DejaVu Sans,FontSize=15,PrimaryColour=&H0046D0F7&,"
            f"OutlineColour=&H00000000&,BorderStyle=1,Outline=2,Shadow=0,"
            f"Alignment=2,MarginV={subtitle_margin_v}"
        )
        filter_parts.append(f"[0:v]subtitles='{escaped_srt}':force_style='{style}'[vout]")
        video_map = "[vout]"

    if filter_parts:
        cmd.extend(["-filter_complex", ";".join(filter_parts)])

    cmd.extend(
        [
            "-map",
            video_map,
            "-map",
            audio_map,
            "-c:v",
            "libx264",
            "-preset",
            "veryfast",
            "-crf",
            "23",
            "-pix_fmt",
            "yuv420p",
            "-c:a",
            "aac",
            "-b:a",
            "128k",
            "-movflags",
            "+faststart",
            "-shortest",
            str(output_path),
        ]
    )
    return cmd
