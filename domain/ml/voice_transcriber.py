"""Voice-to-text clinical symptom transcription using the Gemini Audio API."""

from __future__ import annotations

import base64
import re
from dataclasses import dataclass
from pathlib import Path
from typing import Any

try:
    import httpx
except ImportError:
    httpx = None  # type: ignore[assignment]

from domain.ml.symptom_parser import (
    GEMINI_MODEL_CASCADE,
    _RETRYABLE_STATUS_CODES,
    resolve_llm_config,
)


@dataclass(frozen=True)
class TranscriptionResult:
    """Clean clinical sentence produced from recorded voice audio."""

    transcript: str
    mode: str
    language: str = "en"
    note: str = ""


def _format_clinical_sentence(raw: str) -> str:
    cleaned = re.sub(r"\s+", " ", raw).strip()
    if not cleaned:
        return ""
    cleaned = cleaned[0].upper() + cleaned[1:]
    if cleaned[-1] not in ".!?":
        cleaned += "."
    return cleaned


_EXTENSION_TO_MIME: dict[str, str] = {
    ".m4a": "audio/mp4",
    ".mp4": "audio/mp4",
    ".aac": "audio/aac",
    ".webm": "audio/webm",
    ".wav": "audio/wav",
    ".ogg": "audio/ogg",
    ".opus": "audio/ogg",
    ".mp3": "audio/mpeg",
    ".flac": "audio/flac",
}


def _resolve_audio_mime_type(filename: str, mime_type: str | None) -> str:
    """Return a valid audio MIME type, inferring from filename when generic."""
    clean = (mime_type or "").split(";")[0].strip().lower()
    if clean.startswith("audio/"):
        return clean
    ext = Path(filename or "").suffix.lower()
    return _EXTENSION_TO_MIME.get(ext, "audio/webm")


def _transcribe_with_gemini_audio(
    audio_bytes: bytes,
    mime_type: str,
    api_key: str,
    *,
    http_client: Any = None,
) -> TranscriptionResult:
    if httpx is None and http_client is None:
        raise RuntimeError("httpx is required for Gemini audio transcription.")
    b64_audio = base64.b64encode(audio_bytes).decode("ascii")
    clean_mime = mime_type.split(";")[0].strip() or "audio/webm"
    prompt = (
        "Transcribe this patient's spoken medical symptom description accurately into "
        "one or two clean, punctuated English sentences. Preserve exact symptom descriptions "
        "and negations (e.g., 'no fever'). Output ONLY the transcribed sentence text with no extra commentary."
    )

    owns_client = http_client is None
    client = http_client or httpx.Client(timeout=20.0)
    last_exc: Exception | None = None
    try:
        for idx, model_name in enumerate(GEMINI_MODEL_CASCADE):
            url = (
                f"https://generativelanguage.googleapis.com/v1beta/models/"
                f"{model_name}:generateContent?key={api_key}"
            )
            resp = client.post(
                url,
                json={
                    "contents": [
                        {
                            "parts": [
                                {"text": prompt},
                                {
                                    "inline_data": {
                                        "mime_type": clean_mime,
                                        "data": b64_audio,
                                    }
                                },
                            ]
                        }
                    ],
                    "generationConfig": {"temperature": 0.0},
                },
            )
            if resp.status_code in _RETRYABLE_STATUS_CODES and idx < len(GEMINI_MODEL_CASCADE) - 1:
                last_exc = httpx.HTTPStatusError(
                    f"HTTP {resp.status_code} for {model_name}",
                    request=resp.request,
                    response=resp,
                )
                continue
            resp.raise_for_status()
            body = resp.json()
            text = body["candidates"][0]["content"]["parts"][0]["text"]
            return TranscriptionResult(
                transcript=_format_clinical_sentence(text),
                mode=f"gemini_audio:{model_name}",
                language="en",
                note=f"Transcribed via Gemini Audio ({model_name}).",
            )
        assert last_exc is not None
        raise last_exc
    finally:
        if owns_client:
            client.close()


def transcribe_audio_bytes(
    audio_bytes: bytes,
    *,
    filename: str = "recording.webm",
    mime_type: str = "audio/webm",
    engine: str = "auto",
    api_key: str | None = None,
    http_client: Any = None,
) -> TranscriptionResult:
    """Convert recorded audio bytes into a clean English clinical sentence using Gemini Audio."""
    del engine  # Retained for API signature compatibility; Gemini is the sole transcription backend.
    if not audio_bytes:
        raise ValueError("Uploaded audio clip is empty.")

    resolved_mime = _resolve_audio_mime_type(filename, mime_type)
    prov, key, _, _ = resolve_llm_config("gemini", api_key)
    if prov != "gemini" or not key:
        raise RuntimeError(
            "Voice audio transcription requires a configured GEMINI_API_KEY "
            "(set it in backend environment variables or Settings)."
        )
    return _transcribe_with_gemini_audio(
        audio_bytes, resolved_mime, key, http_client=http_client
    )
