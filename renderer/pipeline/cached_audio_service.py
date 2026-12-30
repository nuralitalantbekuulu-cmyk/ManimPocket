"""Air-gapped CachedAudioService for manim-voiceover inside --network=none Docker."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path
from typing import Any


def hash_voiceover_text(text: str) -> str:
    """Stable SHA-256 key linking Phase 1 audio files to Phase 2 VoiceoverScene."""
    normalized = " ".join(text.strip().split())
    return hashlib.sha256(normalized.encode("utf-8")).hexdigest()[:16]


class CachedAudioService:
    """Drop-in replacement for online TTS services inside the isolated renderer.

    Reads a read-only `audio_manifest.json` created during Phase 1 pre-stage
    so user Manim scripts NEVER need network access during execution.
    """

    def __init__(self, manifest_path: str | Path) -> None:
        self.manifest_path = Path(manifest_path)
        self.cache_dir = self.manifest_path.parent
        raw = json.loads(self.manifest_path.read_text(encoding="utf-8"))
        self._entries: dict[str, dict[str, Any]] = raw.get("entries", {})

    def generate_from_text(
        self,
        text: str,
        cache_dir: str | None = None,
        path: str | None = None,
        **kwargs: Any,
    ) -> dict[str, Any]:
        key = hash_voiceover_text(text)
        entry = self._entries.get(key)
        if entry is None:
            raise FileNotFoundError(
                f"Pre-staged voiceover audio not found for text hash '{key}'. "
                "Ensure Phase 1 TTS pre-stage completed for all voiceover blocks."
            )

        audio_file = self.cache_dir / entry["filename"]
        return {
            "input_text": text,
            "input_data": {"input_text": text, "service": "cached_airgap"},
            "original_audio": str(audio_file),
            "final_audio": str(audio_file),
            "duration": float(entry["duration_sec"]),
        }
