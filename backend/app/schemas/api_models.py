"""Pydantic v2 request/response schemas matching ManimPocket Step 1 contracts."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, Field


class VideoPresetDTO(BaseModel):
    aspect_ratio: Literal["16:9", "9:16", "1:1"] = "9:16"
    quality: Literal["draft_480p", "hd_720p", "fhd_1080p", "gif", "png"] = "hd_720p"
    fps: int = Field(default=30, ge=15, le=60)
    format: Literal["mp4", "gif", "png"] = "mp4"


class VoiceoverSegmentDTO(BaseModel):
    index: int = Field(ge=0)
    text: str = Field(min_length=1, max_length=600)
    audio_id: str | None = None


class AudioConfigDTO(BaseModel):
    mode: Literal["ai_tts", "mic_recording"] = "ai_tts"
    tts_voice_id: str = "ru-RU-DmitryNeural"
    tts_provider: Literal["edge_tts", "silero", "openai", "elevenlabs"] = "edge_tts"
    speech_rate: float = Field(default=1.0, ge=0.8, le=1.5)
    intonation: str = "friendly_3b1b"
    segments: list[VoiceoverSegmentDTO] = Field(default_factory=list)
    bgm_track_id: str | None = "3b1b_ambient_piano"
    bgm_volume_db: float = Field(default=-18.0, ge=-40.0, le=0.0)
    auto_ducking: bool = True
    sfx_events: list[str] = Field(default_factory=list)
    burn_in_subtitles: bool = True
    export_srt: bool = True


class RenderCreateRequest(BaseModel):
    project_id: str = Field(min_length=1, max_length=120)
    scene_class: str | None = None
    code: str = Field(min_length=1, max_length=24_000)
    video_preset: VideoPresetDTO = Field(default_factory=VideoPresetDTO)
    audio_config: AudioConfigDTO = Field(default_factory=AudioConfigDTO)
    fcm_token: str | None = None


class RenderCreateResponse(BaseModel):
    job_id: str
    cache_key: str
    cache_hit: bool
    status: Literal["queued", "completed"]
    scene_class: str
    voiceover_count: int
    ws_url: str
    estimated_seconds: int
    video_url: str | None = None
    srt_url: str | None = None


class TtsVoiceDTO(BaseModel):
    id: str
    provider: str
    display_name: str
    lang: str
    gender: str


class TtsVoicesResponse(BaseModel):
    voices: list[TtsVoiceDTO]


class AudioUploadResponse(BaseModel):
    audio_id: str
    filename: str
    content_type: str
    size_bytes: int
    normalized_loudness_lufs: float = -16.0
    status: str = "ready"


class CopilotGenerateRequest(BaseModel):
    prompt: str = Field(min_length=3, max_length=600)
    aspect_ratio: Literal["16:9", "9:16", "1:1"] = "9:16"
    lang: str = "ru"


class CopilotGenerateResponse(BaseModel):
    scene_class: str
    code: str
    segments: list[VoiceoverSegmentDTO]
    explanation: str


class CopilotFixRequest(BaseModel):
    code: str = Field(min_length=1, max_length=24_000)
    error_message: str = Field(min_length=1, max_length=2_000)


class CopilotFixResponse(BaseModel):
    fixed_code: str
    summary: str
    is_valid: bool
