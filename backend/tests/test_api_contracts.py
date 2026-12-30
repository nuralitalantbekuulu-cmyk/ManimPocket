"""Unit tests for FastAPI v1 contracts, Copilot, rate limiting, and worker pipeline."""

from __future__ import annotations

import asyncio
import sys
import tempfile
import unittest
from pathlib import Path

from fastapi import HTTPException
from starlette.requests import Request

ROOT = Path(__file__).resolve().parents[2]
if str(ROOT) not in sys.path:
    sys.path.insert(0, str(ROOT))

from backend.app.api.v1.routes import (
    MAX_AUDIO_UPLOAD_BYTES,
    copilot_fix_error,
    copilot_generate_scene,
    create_render_job,
    get_render_status,
    list_tts_voices,
    render_rate_limiter,
    store,
    validate_and_register_audio_upload,
)
from backend.app.main import create_app
from backend.app.schemas.api_models import (
    AudioConfigDTO,
    CopilotFixRequest,
    CopilotGenerateRequest,
    RenderCreateRequest,
    VideoPresetDTO,
)
from backend.app.security.ast_validator import validate_manim_source
from backend.app.workers.tasks import build_fcm_push_payload, execute_render_pipeline
from renderer.pipeline.render_worker import RenderJobConfig


VALID_CODE = '''
from manim import *
from manim_voiceover import VoiceoverScene


class ApiDemo(VoiceoverScene):
    def construct(self):
        c = Circle(color=BLUE)
        with self.voiceover(text="Привет, мир!") as tracker:
            self.play(Create(c), run_time=tracker.duration)
'''


def _mock_request(ip: str = "127.0.0.1") -> Request:
    return Request(
        scope={
            "type": "http",
            "method": "POST",
            "path": "/api/v1/renders",
            "headers": [],
            "client": (ip, 50000),
        }
    )


class ApiContractTests(unittest.TestCase):
    def setUp(self) -> None:
        store.clear()

    def test_app_registers_expected_routes(self) -> None:
        from backend.app.api.v1.routes import router as v1_router

        app = create_app()
        openapi_paths = set(app.openapi()["paths"].keys())
        self.assertIn("/health", openapi_paths)
        self.assertIn("/api/v1/tts/voices", openapi_paths)
        self.assertIn("/api/v1/audio/validate", openapi_paths)
        self.assertIn("/api/v1/renders", openapi_paths)
        self.assertIn("/api/v1/renders/{job_id}", openapi_paths)
        self.assertIn("/api/v1/copilot/generate", openapi_paths)
        self.assertIn("/api/v1/copilot/fix-error", openapi_paths)

        ws_paths = {getattr(r, "path", "") for r in v1_router.routes}
        self.assertIn("/api/v1/ws/renders/{job_id}", ws_paths)

    def test_tts_voices_filter_by_language(self) -> None:
        ru = asyncio.run(list_tts_voices(lang="ru"))
        self.assertGreaterEqual(len(ru.voices), 2)
        self.assertTrue(all(v.lang.startswith("ru") for v in ru.voices))

        ky = asyncio.run(list_tts_voices(lang="ky"))
        self.assertEqual(len(ky.voices), 1)
        self.assertEqual(ky.voices[0].lang, "ky-KG")

    def test_render_job_sha256_cache_hit_on_identical_request(self) -> None:
        payload = RenderCreateRequest(
            project_id="prj_demo",
            code=VALID_CODE,
            video_preset=VideoPresetDTO(aspect_ratio="9:16", quality="hd_720p"),
            audio_config=AudioConfigDTO(tts_voice_id="ru-RU-DmitryNeural"),
        )
        req = _mock_request()
        first = asyncio.run(create_render_job(payload, req))
        self.assertFalse(first.cache_hit)
        self.assertEqual(first.status, "queued")
        self.assertEqual(first.scene_class, "ApiDemo")
        self.assertEqual(first.voiceover_count, 1)

        second = asyncio.run(create_render_job(payload, req))
        self.assertTrue(second.cache_hit)
        self.assertEqual(second.job_id, first.job_id)
        self.assertEqual(second.cache_key, first.cache_key)

        status_data = asyncio.run(get_render_status(first.job_id))
        self.assertEqual(status_data["scene_class"], "ApiDemo")

    def test_render_job_blocks_unsafe_code_with_400(self) -> None:
        payload = RenderCreateRequest(
            project_id="prj_bad",
            code="import os\nfrom manim import *\nclass X(Scene):\n    def construct(self): pass\n",
        )
        with self.assertRaises(HTTPException) as ctx:
            asyncio.run(create_render_job(payload, _mock_request()))
        self.assertEqual(ctx.exception.status_code, 400)

    def test_audio_upload_validation(self) -> None:
        ok = validate_and_register_audio_upload(
            filename="voice.m4a",
            content_type="audio/m4a",
            size_bytes=512_000,
        )
        self.assertTrue(ok.audio_id.startswith("aud_"))
        self.assertEqual(ok.normalized_loudness_lufs, -16.0)

        with self.assertRaises(HTTPException) as bad_type:
            validate_and_register_audio_upload(
                filename="malware.exe",
                content_type="application/octet-stream",
                size_bytes=120,
            )
        self.assertEqual(bad_type.exception.status_code, 415)

        with self.assertRaises(HTTPException) as too_large:
            validate_and_register_audio_upload(
                filename="huge.wav",
                content_type="audio/wav",
                size_bytes=MAX_AUDIO_UPLOAD_BYTES + 1,
            )
        self.assertEqual(too_large.exception.status_code, 413)

    def test_copilot_generate_returns_safe_scene(self) -> None:
        resp = asyncio.run(
            copilot_generate_scene(
                CopilotGenerateRequest(
                    prompt="Объясни теорему Пифагора за 30 секунд",
                    aspect_ratio="9:16",
                ),
                _mock_request(),
            )
        )
        validation = validate_manim_source(resp.code)
        self.assertTrue(validation.is_safe)
        self.assertEqual(resp.scene_class, "PythagorasCopilot")
        self.assertGreaterEqual(len(resp.segments), 2)

    def test_copilot_fix_strips_forbidden_imports_and_balances_latex(self) -> None:
        broken = (
            "import os\n"
            "from manim import *\n"
            "from manim_voiceover import VoiceoverScene\n"
            "class BrokenScene(VoiceoverScene):\n"
            "    def construct(self):\n"
            '        eq = MathTex(r"\\frac{a}{b")\n'
            "        self.play(Write(eq))\n"
        )
        resp = asyncio.run(
            copilot_fix_error(
                CopilotFixRequest(
                    code=broken,
                    error_message="AST_VALIDATION_FAILED: os / Missing }",
                ),
                _mock_request(),
            )
        )
        self.assertTrue(resp.is_valid)
        self.assertNotIn("import os", resp.fixed_code)
        self.assertIn(r"\frac{a}{b}", resp.fixed_code)
        self.assertTrue(validate_manim_source(resp.fixed_code).is_safe)

    def test_rate_limiter_returns_429_when_quota_exceeded(self) -> None:
        for _ in range(render_rate_limiter.max_requests):
            render_rate_limiter.check("10.0.0.5")
        with self.assertRaises(HTTPException) as ctx:
            render_rate_limiter.check("10.0.0.5")
        self.assertEqual(ctx.exception.status_code, 429)
        self.assertIn("Retry-After", ctx.exception.headers or {})

    def test_worker_pipeline_dry_run_and_fcm_payload(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            cfg = RenderJobConfig(
                job_id="rnd_worker_1",
                scene_class="ApiDemo",
                code=VALID_CODE,
                aspect_ratio="9:16",
                quality="hd_720p",
            )
            result = execute_render_pipeline(
                job_id="rnd_worker_1",
                config=cfg,
                work_dir=Path(tmp),
                dry_run=True,
            )
            self.assertEqual(result["status"], "completed")
            self.assertTrue(Path(result["scene_path"]).exists())
            self.assertTrue(Path(result["manifest_path"]).exists())
            self.assertTrue(Path(result["srt_path"]).exists())
            self.assertIn("--network=none", result["docker_cmd"])

            push = build_fcm_push_payload(
                job_id="rnd_worker_1",
                video_url=result["video_url"],
            )
            self.assertEqual(
                push["data"]["deep_link"],
                "manimpocket://playground?job_id=rnd_worker_1",
            )


if __name__ == "__main__":
    unittest.main()
