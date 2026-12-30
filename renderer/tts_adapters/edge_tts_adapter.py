"""Edge-TTS adapter for fast, free MVP voiceover synthesis (RU / EN / KY / TR)."""

from __future__ import annotations

from pathlib import Path

from .base import BaseTTSAdapter, SynthesisRequest, SynthesisResult, VoiceMetadata


DEFAULT_EDGE_VOICES: tuple[VoiceMetadata, ...] = (
    VoiceMetadata(
        id="ru-RU-DmitryNeural",
        display_name="Дмитрий",
        provider="edge_tts",
        lang="ru-RU",
        gender="male",
    ),
    VoiceMetadata(
        id="ru-RU-SvetlanaNeural",
        display_name="Светлана",
        provider="edge_tts",
        lang="ru-RU",
        gender="female",
    ),
    VoiceMetadata(
        id="en-US-BrianMultilingualNeural",
        display_name="Brian",
        provider="edge_tts",
        lang="en-US",
        gender="male",
    ),
    VoiceMetadata(
        id="ky-KG-NurlanNeural",
        display_name="Нурлан",
        provider="edge_tts",
        lang="ky-KG",
        gender="male",
    ),
    VoiceMetadata(
        id="tr-TR-AhmetNeural",
        display_name="Ahmet",
        provider="edge_tts",
        lang="tr-TR",
        gender="male",
    ),
)


def format_edge_rate(speech_rate: float) -> str:
    """Convert multiplier (0.8..1.5) to Edge-TTS percentage delta (e.g. +15%)."""
    clamped = max(0.8, min(1.5, speech_rate))
    percent = round((clamped - 1.0) * 100)
    return f"{percent:+d}%"


class EdgeTTSAdapter(BaseTTSAdapter):
    @property
    def provider_name(self) -> str:
        return "edge_tts"

    def list_voices(self, lang_prefix: str | None = None) -> list[VoiceMetadata]:
        if not lang_prefix:
            return list(DEFAULT_EDGE_VOICES)
        prefix = lang_prefix.lower()
        return [
            voice
            for voice in DEFAULT_EDGE_VOICES
            if voice.lang.lower().startswith(prefix)
        ]

    async def synthesize(self, request: SynthesisRequest) -> SynthesisResult:
        import edge_tts  # Imported lazily so unit tests run without optional dep

        output_path = Path(request.output_path)
        output_path.parent.mkdir(parents=True, exist_ok=True)
        rate_str = format_edge_rate(request.speech_rate)

        communicate = edge_tts.Communicate(
            text=request.text,
            voice=request.voice_id,
            rate=rate_str,
        )
        await communicate.save(str(output_path))

        return SynthesisResult(
            audio_path=output_path,
            voice_id=request.voice_id,
            provider=self.provider_name,
            rate_string=rate_str,
        )
