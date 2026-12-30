"""FastAPI application entrypoint for ManimPocket backend."""

from __future__ import annotations

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from backend.app.api.v1.routes import router as v1_router


def create_app() -> FastAPI:
    app = FastAPI(
        title="ManimPocket Cloud API",
        version="0.1.0",
        description="API для интерактивного обучения Manim CE и облачного рендера с озвучкой.",
    )

    app.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    @app.get("/health", tags=["system"])
    async def health_check() -> dict[str, str]:
        return {"status": "ok", "service": "manimpocket-api"}

    app.include_router(v1_router)
    return app


app = create_app()
