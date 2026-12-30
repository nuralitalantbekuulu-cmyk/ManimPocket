"""Modular TTS adapter interface for Phase 1 pre-stage audio generation."""

from __future__ import annotations

from abc import ABC, abstractmethod
from dataclasses import dataclass
from pathlib import Path


@dataclass(frozen=True)
class VoiceMetadata:
    id: str
    display_name: str
    provider: str
    lang: str
    gender: str


@dataclass(frozen=True)
class SynthesisRequest:
    text: str
    voice_id: str
    output_path: Path
    speech_rate: float = 1.0  # 0.8 .. 1.5
    style: str = "neutral"


@dataclass(frozen=True)
class SynthesisResult:
    audio_path: Path
    voice_id: str
    provider: str
    rate_string: str


class BaseTTSAdapter(ABC):
    @property
    @abstractmethod
    def provider_name(self) -> str:
        """Short identifier of TTS backend (edge_tts, silero, openai, elevenlabs)."""

    @abstractmethod
    def list_voices(self, lang_prefix: str | None = None) -> list[VoiceMetadata]:
        """Return supported voices optionally filtered by language prefix."""

    @abstractmethod
    async def synthesize(self, request: SynthesisRequest) -> SynthesisResult:
        """Synthesize text into a local audio file on the host pre-stage."""
