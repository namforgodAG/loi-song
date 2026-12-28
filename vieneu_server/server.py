"""
Máy chủ VieNeu-TTS (Neu-TTS) giọng Miền Nam Việt Nam cho ứng dụng Lời Sống.

Cung cấp API chuẩn OpenAI:
  - GET  /health
  - GET  /v1/voices
  - POST /v1/audio/speech   (trả về audio/wav)

Mặc định dùng giọng Nữ Miền Nam: "Thùy Dung" (VieNeu-TTS v3 Turbo).
Không phụ thuộc bộ đọc TTS có sẵn trên điện thoại Android/iOS.
"""

from __future__ import annotations

import io
import os
from typing import Optional

import soundfile as sf
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import Response
from pydantic import BaseModel, Field

DEFAULT_VOICE = os.getenv("VIENEU_DEFAULT_VOICE", "Thùy Dung")

SOUTHERN_VOICES = [
    {"id": "Thùy Dung", "gender": "Nữ", "region": "Miền Nam", "recommended": True},
    {"id": "Thái Sơn", "gender": "Nam", "region": "Miền Nam", "recommended": False},
    {"id": "Thục Đoan", "gender": "Nữ", "region": "Miền Nam", "recommended": False},
    {"id": "Minh Triết", "gender": "Nam", "region": "Miền Nam", "recommended": False},
    {"id": "Mỹ Duyên", "gender": "Nữ", "region": "Miền Nam", "recommended": False},
    {"id": "Đức Trí", "gender": "Nam", "region": "Miền Nam", "recommended": False},
    {"id": "Kim Thanh", "gender": "Nữ", "region": "Miền Nam", "recommended": False},
    {"id": "Adam", "gender": "Nam", "region": "Miền Nam", "recommended": False},
]

app = FastAPI(title="Lời Sống — VieNeu-TTS Server (Miền Nam)")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

_tts_instance = None


def _get_tts():
    global _tts_instance
    if _tts_instance is None:
        from vieneu import Vieneu  # type: ignore

        _tts_instance = Vieneu()
    return _tts_instance


class SpeechRequest(BaseModel):
    model: str = Field(default="vieneu-tts-v3-turbo")
    input: str = Field(..., min_length=1, max_length=4000)
    voice: str = Field(default=DEFAULT_VOICE)
    speed: float = Field(default=1.0, ge=0.5, le=2.0)
    response_format: Optional[str] = Field(default="wav")


@app.get("/health")
def health():
    return {
        "status": "ok",
        "engine": "VieNeu-TTS v3 Turbo",
        "default_voice": DEFAULT_VOICE,
        "region": "Southern Vietnamese (Miền Nam)",
    }


@app.get("/v1/voices")
def list_voices():
    return {"default_voice": DEFAULT_VOICE, "voices": SOUTHERN_VOICES}


@app.post("/v1/audio/speech")
def synthesize_speech(req: SpeechRequest):
    text = req.input.strip()
    if not text:
        raise HTTPException(status_code=400, detail="Nội dung văn bản trống.")

    try:
        tts = _get_tts()
        audio = tts.infer(text=text, voice=req.voice or DEFAULT_VOICE)
        sample_rate = getattr(tts, "sample_rate", 48000)
        buf = io.BytesIO()
        sf.write(buf, audio, sample_rate, format="WAV")
        return Response(content=buf.getvalue(), media_type="audio/wav")
    except Exception as exc:  # pragma: no cover - runtime dependency
        raise HTTPException(
            status_code=500,
            detail=f"Không thể tổng hợp giọng đọc VieNeu-TTS: {exc}",
        ) from exc
