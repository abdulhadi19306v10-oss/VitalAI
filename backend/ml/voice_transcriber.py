"""Offline-capable voice-to-text transcription using faster-whisper with Gemini audio fallback."""

from __future__ import annotations

import base64
import importlib.util
import os
import re
import tempfile
import threading
from dataclasses import dataclass
from pathlib import Path
from typing import Any

try:
    import httpx
except ImportError:
    httpx = None  # type: ignore[assignment]

from backend.ml.symptom_parser import (
    GEMINI_MODEL_CASCADE,
    _RETRYABLE_STATUS_CODES,
    resolve_llm_config,
)

CLINICAL_STT_PROMPT = (
    "Clinical symptom intake note. Patient reports symptoms such as chest pain, "
    "shortness of breath, dyspnea, sweating, diaphoresis, high fever, chills, cough, "
    "phlegm, blood in sputum, headache, dizziness, nausea, vomiting, diarrhea, "
    "abdominal pain, skin rash, itching, joint pain, muscle pain, fatigue, "
    "palpitations, fast heart rate, stiff neck, blurred vision, slurred speech, "
    "weakness on one side, yellowish skin, dark urine, burning urination."
)

_MODEL_LOCK = threading.Lock()
_CACHED_WHISPER_MODEL: Any = None
_CACHED_WHISPER_NAME: str | None = None


@dataclass(frozen=True)
class TranscriptionResult:
    """Clean clinical sentence produced from recorded voice audio."""

    transcript: str
    mode: str
    language: str = "en"
    note: str = ""


def is_local_stt_available() -> bool:
    """Return True when faster-whisper is installed in the Python environment."""
    return importlib.util.find_spec("faster_whisper") is not None


def _format_clinical_sentence(raw: str) -> str:
    cleaned = re.sub(r"\s+", " ", raw).strip()
    if not cleaned:
        return ""
    cleaned = cleaned[0].upper() + cleaned[1:]
    if cleaned[-1] not in ".!?":
        cleaned += "."
    return cleaned


def _get_whisper_model(model_size: str) -> Any:
    global _CACHED_WHISPER_MODEL, _CACHED_WHISPER_NAME
    with _MODEL_LOCK:
        if _CACHED_WHISPER_MODEL is not None and _CACHED_WHISPER_NAME == model_size:
            return _CACHED_WHISPER_MODEL
        from faster_whisper import WhisperModel

        _CACHED_WHISPER_MODEL = WhisperModel(
            model_size,
            device="cpu",
            compute_type="int8",
        )
        _CACHED_WHISPER_NAME = model_size
        return _CACHED_WHISPER_MODEL


def _transcribe_with_faster_whisper(
    audio_bytes: bytes,
    suffix: str,
    model_size: str,
) -> TranscriptionResult:
    model = _get_whisper_model(model_size)
    safe_suffix = suffix if suffix.startswith(".") else f".{suffix}"
    with tempfile.NamedTemporaryFile(delete=False, suffix=safe_suffix) as tmp:
        tmp.write(audio_bytes)
        tmp_path = Path(tmp.name)

    try:
        segments, info = model.transcribe(
            str(tmp_path),
            language="en",
            beam_size=1,
            vad_filter=True,
            initial_prompt=CLINICAL_STT_PROMPT,
        )
        raw_text = " ".join(seg.text.strip() for seg in segments if seg.text.strip())
        sentence = _format_clinical_sentence(raw_text)
        lang = getattr(info, "language", "en") or "en"
        return TranscriptionResult(
            transcript=sentence,
            mode=f"faster_whisper:{model_size}",
            language=str(lang),
            note=f"Transcribed offline using faster-whisper ({model_size}, CPU INT8).",
        )
    finally:
        try:
            tmp_path.unlink(missing_ok=True)
        except OSError:
            pass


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
    """Convert recorded audio bytes into a clean English clinical sentence.

    Engine priority ('auto'):
      1. Offline local faster-whisper (`base.en` INT8 on CPU)
      2. Gemini Audio fallback (when faster-whisper isn't installed or fails)
    """
    if not audio_bytes:
        raise ValueError("Uploaded audio clip is empty.")

    requested = (engine or "auto").strip().lower()
    model_size = os.getenv("WHISPER_MODEL", "base.en").strip() or "base.en"
    suffix = Path(filename).suffix or ".webm"

    if requested == "gemini":
        prov, key, _, _ = resolve_llm_config("gemini", api_key)
        if prov != "gemini" or not key:
            raise RuntimeError("Gemini API key is not configured for audio transcription.")
        return _transcribe_with_gemini_audio(
            audio_bytes, mime_type, key, http_client=http_client
        )

    local_error: Exception | None = None
    if is_local_stt_available():
        try:
            return _transcribe_with_faster_whisper(audio_bytes, suffix, model_size)
        except Exception as exc:
            local_error = exc
            if requested == "whisper":
                raise

    # Fallback to Gemini native audio if local faster-whisper is missing or errored
    prov, key, _, _ = resolve_llm_config("gemini", api_key)
    if prov == "gemini" and key:
        return _transcribe_with_gemini_audio(
            audio_bytes, mime_type, key, http_client=http_client
        )

    if local_error is not None:
        raise RuntimeError(f"Offline Whisper transcription failed: {local_error}") from local_error
    raise RuntimeError(
        "Offline speech-to-text requires `faster-whisper` (`pip install faster-whisper`) "
        "or a configured GEMINI_API_KEY."
    )
