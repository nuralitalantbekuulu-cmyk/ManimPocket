"""Unit tests for AST security validator, presets, Edge-TTS rate, FFmpeg ducking, and manifest."""

from __future__ import annotations

import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from backend.app.security.ast_validator import validate_manim_source
from renderer.ffmpeg.audio_pipeline import (
    TimedSubtitle,
    build_final_mix_command,
    build_normalize_voice_command,
    build_srt_content,
    format_srt_timestamp,
)
from renderer.pipeline.cached_audio_service import CachedAudioService
from renderer.pipeline.render_worker import (
    RenderJobConfig,
    compute_render_cache_key,
    plan_render_execution,
    write_audio_manifest,
)
from renderer.presets.video_presets import resolve_video_preset
from renderer.tts_adapters.edge_tts_adapter import EdgeTTSAdapter, format_edge_rate


SAFE_SCENE = '''
from manim import *
from manim_voiceover import VoiceoverScene


class DemoScene(VoiceoverScene):
    def construct(self):
        c = Circle(radius=1.5, color=BLUE)
        with self.voiceover(text="Привет, нарисуем окружность.") as tracker:
            self.play(Create(c), run_time=tracker.duration)
        with self.voiceover(text="Готово!") as tracker:
            self.wait(tracker.duration)
'''


class AstValidatorTests(unittest.TestCase):
    def test_accepts_safe_manim_voiceover_scene_and_extracts_segments(self) -> None:
        res = validate_manim_source(SAFE_SCENE)
        self.assertTrue(res.is_safe)
        self.assertEqual(res.scene_classes, ["DemoScene"])
        self.assertEqual(len(res.voiceover_segments), 2)
        self.assertEqual(res.voiceover_segments[0].text, "Привет, нарисуем окружность.")
        self.assertEqual(res.voiceover_segments[1].text, "Готово!")

    def test_blocks_forbidden_imports_and_calls(self) -> None:
        malicious = '''
import os
import subprocess
from manim import *

class Bad(Scene):
    def construct(self):
        open("/etc/passwd")
        eval("1+1")
        x = ().__class__.__mro__
'''
        res = validate_manim_source(malicious)
        self.assertFalse(res.is_safe)
        joined = "\n".join(res.errors)
        self.assertIn("os", joined)
        self.assertIn("subprocess", joined)
        self.assertIn("open()", joined)
        self.assertIn("eval()", joined)
        self.assertIn("__class__", joined)

    def test_requires_scene_subclass(self) -> None:
        res = validate_manim_source("x = 1 + 2\n")
        self.assertFalse(res.is_safe)
        self.assertTrue(any("класс сцены" in e for e in res.errors))


class RendererPipelineTests(unittest.TestCase):
    def test_video_presets_support_9_16_with_reels_safe_margin(self) -> None:
        p916 = resolve_video_preset("9:16", "fhd_1080p")
        self.assertEqual((p916.width, p916.height, p916.fps), (1080, 1920, 60))
        self.assertGreater(p916.subtitle_margin_v, 150)

        p169 = resolve_video_preset("16:9", "hd_720p")
        self.assertEqual((p169.width, p169.height, p169.fps), (1280, 720, 30))

        p11 = resolve_video_preset("1:1", "draft_480p")
        self.assertEqual((p11.width, p11.height, p11.fps), (480, 480, 15))

    def test_edge_tts_rate_and_voices_include_ru_en_ky(self) -> None:
        self.assertEqual(format_edge_rate(1.0), "+0%")
        self.assertEqual(format_edge_rate(1.25), "+25%")
        self.assertEqual(format_edge_rate(0.8), "-20%")
        self.assertEqual(format_edge_rate(2.5), "+50%")  # clamped

        adapter = EdgeTTSAdapter()
        self.assertTrue(adapter.list_voices("ru"))
        self.assertTrue(adapter.list_voices("en"))
        self.assertTrue(adapter.list_voices("ky"))

    def test_srt_formatting_and_ffmpeg_auto_ducking(self) -> None:
        self.assertEqual(format_srt_timestamp(0.0), "00:00:00,000")
        self.assertEqual(format_srt_timestamp(65.432), "00:01:05,432")

        srt = build_srt_content(
            [
                TimedSubtitle(1, 0.0, 2.5, "Первая реплика"),
                TimedSubtitle(2, 2.5, 5.2, "Вторая реплика"),
            ]
        )
        self.assertIn("00:00:00,000 --> 00:00:02,500", srt)
        self.assertIn("Вторая реплика", srt)

        norm_cmd = build_normalize_voice_command(Path("in.m4a"), Path("out.wav"))
        self.assertIn("afftdn=nf=-25,loudnorm=I=-16:TP=-1.5:LRA=11", norm_cmd)

        mix_cmd = build_final_mix_command(
            video_path=Path("raw.mp4"),
            voice_path=Path("voice.wav"),
            output_path=Path("final.mp4"),
            bgm_path=Path("bgm.mp3"),
            auto_ducking=True,
            srt_path=Path("subtitles.srt"),
            subtitle_margin_v=190,
        )
        filter_idx = mix_cmd.index("-filter_complex") + 1
        fc = mix_cmd[filter_idx]
        self.assertIn("sidechaincompress", fc)
        self.assertIn("MarginV=190", fc)

    def test_air_gapped_manifest_and_execution_plan(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            job_dir = Path(tmp)
            manifest, srt = write_audio_manifest(
                output_dir=job_dir / "input",
                segments=[
                    ("Первая фраза", "seg_0.wav", 2.4),
                    ("Вторая фраза", "seg_1.wav", 3.1),
                ],
            )
            self.assertTrue(manifest.exists())
            self.assertTrue(srt.exists())

            service = CachedAudioService(manifest)
            entry = service.generate_from_text("Первая  фраза")
            self.assertAlmostEqual(entry["duration"], 2.4)
            self.assertTrue(entry["final_audio"].endswith("seg_0.wav"))

            cfg = RenderJobConfig(
                job_id="rnd_1",
                scene_class="DemoScene",
                code=SAFE_SCENE,
                aspect_ratio="9:16",
                quality="hd_720p",
            )
            plan = plan_render_execution(cfg, job_dir)
            self.assertEqual(plan["cache_key"], compute_render_cache_key(cfg))
            self.assertIn("--network=none", plan["docker_cmd"])
            self.assertIn("--cpus=2", plan["docker_cmd"])
            self.assertIn("--memory=2g", plan["docker_cmd"])


if __name__ == "__main__":
    unittest.main()
