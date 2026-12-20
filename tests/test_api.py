"""Integration tests for the VitalAI FastAPI endpoints."""

from __future__ import annotations

import io
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

from fastapi.testclient import TestClient

from application.app import create_app


def test_health_and_symptoms_endpoints() -> None:
    client = TestClient(create_app())

    health_resp = client.get("/health")
    assert health_resp.status_code == 200
    health = health_resp.json()
    assert health["status"] == "ok"
    assert health["model_loaded"] is True
    assert health["n_features"] == 131
    assert health["n_classes"] == 41
    assert health["kb_diseases"] == 41

    sym_resp = client.get("/symptoms")
    assert sym_resp.status_code == 200
    assert sym_resp.json()["count"] == 131

    search_resp = client.get("/symptoms", params={"q": "chest"})
    assert search_resp.status_code == 200
    keys = [item["key"] for item in search_resp.json()["symptoms"]]
    assert "chest_pain" in keys

    alias_search = client.get("/symptoms", params={"q": "dyspnea"})
    assert alias_search.status_code == 200
    alias_items = alias_search.json()["symptoms"]
    assert any(item["key"] == "breathlessness" and "dyspnea" in item["aliases"] for item in alias_items)

    us_spelling_search = client.get("/symptoms", params={"q": "diarrhea"})
    assert us_spelling_search.status_code == 200
    assert any(item["key"] == "diarrhoea" for item in us_spelling_search.json()["symptoms"])


def test_predict_happy_path_and_normalization() -> None:
    client = TestClient(create_app())
    resp = client.post(
        "/predict",
        json={"symptoms": ["Chest Pain", "dyspnea", "diaphoresis", "breathlessness"], "top_k": 3},
    )
    assert resp.status_code == 200
    body = resp.json()
    assert body["normalized_symptoms"] == ["chest_pain", "breathlessness", "sweating"]
    assert body["predictions"][0]["disease"] == "Heart attack"
    assert len(body["predictions"][0]["supporting_symptoms"]) >= 2
    assert "reasoning_summary" in body["predictions"][0]
    assert "Myocardial Infarction" in body["primary_reasoning"]
    assert len(body["alternative_causes"]) >= 1
    assert len(body["symptom_causes"]) == 3
    assert body["triage"]["urgency"] == "Critical"
    assert len(body["triage"]["red_flags"]) >= 1
    assert len(body["inference_trace"]) >= 3
    assert "not medical advice" in body["disclaimer"].lower()


def test_predict_ambiguous_case_returns_followups() -> None:
    client = TestClient(create_app())
    resp = client.post(
        "/predict",
        json={"symptoms": ["yellowish_skin", "dark_urine", "abdominal_pain"], "top_k": 3},
    )
    assert resp.status_code == 200
    body = resp.json()
    assert body["uncertainty"]["low_confidence"] is True
    assert body["triage"]["differential_alert"] is True
    assert len(body["follow_up_symptoms"]) > 0


def test_predict_rejects_empty_and_unknown_symptoms() -> None:
    client = TestClient(create_app())

    empty_resp = client.post("/predict", json={"symptoms": []})
    assert empty_resp.status_code == 422

    blank_resp = client.post("/predict", json={"symptoms": ["   "]})
    assert blank_resp.status_code == 422

    bad_resp = client.post("/predict", json={"symptoms": ["laser_eyes", "cough"]})
    assert bad_resp.status_code == 400
    assert "laser_eyes" in bad_resp.json()["detail"]["unknown_symptoms"]


def test_metrics_endpoint_and_untrained_503(tmp_path: Path) -> None:
    client = TestClient(create_app())
    metrics_resp = client.get("/metrics", params={"compact": True})
    assert metrics_resp.status_code == 200
    metrics = metrics_resp.json()
    assert metrics["dataset_diagnostics"]["n_train"] == 4920
    assert len(metrics["model_comparison"]) == 3

    untrained_client = TestClient(create_app(artifact_dir=tmp_path))
    assert untrained_client.get("/health").json()["model_loaded"] is False
    pred_503 = untrained_client.post("/predict", json={"symptoms": ["cough"]})
    assert pred_503.status_code == 503


def test_export_docx_produces_valid_word_consultation_note() -> None:
    client = TestClient(create_app())
    resp = client.post(
        "/export-docx",
        json={
            "symptoms": ["Chest Pain", "dyspnea", "sweating"],
            "patient_name": "Jane Doe",
        },
    )
    assert resp.status_code == 200
    assert (
        resp.headers["content-type"]
        == "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
    )
    assert "vitalai_consultation_note.docx" in resp.headers["content-disposition"]

    with zipfile.ZipFile(io.BytesIO(resp.content)) as zf:
        names = set(zf.namelist())
        assert {
            "[Content_Types].xml",
            "_rels/.rels",
            "word/_rels/document.xml.rels",
            "word/styles.xml",
            "word/document.xml",
        }.issubset(names)
        doc_xml = zf.read("word/document.xml")

    root = ET.fromstring(doc_xml)
    ns = {"w": "http://schemas.openxmlformats.org/wordprocessingml/2006/main"}
    full_text = "\n".join(
        t.text or "" for t in root.findall(".//w:t", ns)
    )
    assert "VitalAI Clinical Consultation & Prescription Note" in full_text
    assert "Patient: Jane Doe" in full_text
    assert "CRITICAL" in full_text
    assert "Myocardial Infarction (Heart Attack)" in full_text
    assert "Investigations / Lab Tests Ordered:" in full_text
    assert "Rx  —  Medications, Dosage & Duration:" in full_text
    assert "Doctor's Clinical Notes & Follow-Up Plan:" in full_text


def test_parse_symptoms_endpoint_extracts_and_rejects_blank() -> None:
    client = TestClient(create_app())

    resp = client.post(
        "/parse-symptoms",
        json={
            "text": "chest pain, shortness of breath, diarrhea, no cough",
            "provider": "local",
        },
    )
    assert resp.status_code == 200
    body = resp.json()
    keys = [item["key"] for item in body["matched_symptoms"]]
    assert keys == ["chest_pain", "breathlessness", "diarrhoea"]
    assert "cough" in body["negated_terms"]
    assert body["mode"] == "local_parser"

    blank = client.post("/parse-symptoms", json={"text": "  "})
    assert blank.status_code == 422


def test_predict_with_clinical_context_absent_symptoms_and_accurate_followups() -> None:
    client = TestClient(create_app())
    resp = client.post(
        "/predict",
        json={
            "symptoms": ["chest_pain", "breathlessness", "sweating"],
            "absent_symptoms": ["vomiting"],
            "vitals": {"bp_sys": 155, "bp_dia": 95},
            "demographics": {
                "name": "PT-9041",
                "age": 67,
                "sex": "male",
                "smoking": "active",
                "comorbidities": ["diabetes", "coronary_artery_disease"],
            },
            "chronology": {"onset": "hyperacute_sudden", "duration": "30 minutes"},
            "allergies": ["aspirin_nsaid"],
            "contraindications": ["active_bleeding"],
        },
    )
    assert resp.status_code == 200
    body = resp.json()

    # Absent symptom filtered out of follow-ups & no self-comparison bug
    followup_keys = [f["symptom"] for f in body["follow_up_symptoms"]]
    assert "vomiting" not in followup_keys
    top_display = body["predictions"][0]["display_name"]
    for f in body["follow_up_symptoms"]:
        assert f["clinical_question"]
        assert f"{top_display} vs. {top_display}" not in f["differential_context"]

    # Demographic alerts and contraindications populated via FOL
    triage = body["triage"]
    assert triage["urgency"] == "Critical"
    assert len(triage["demographic_alerts"]) >= 2
    assert len(triage["contraindications"]) >= 2


def test_export_docx_includes_bp_and_contraindications() -> None:
    client = TestClient(create_app())
    resp = client.post(
        "/export-docx",
        json={
            "symptoms": ["itching", "skin_rash", "nodal_skin_eruptions"],
            "patient_name": "Low BP Patient",
            "vitals": {"bp_sys": 88, "bp_dia": 58},
            "demographics": {"age": 54, "sex": "female"},
            "allergies": ["penicillin"],
        },
    )
    assert resp.status_code == 200
    with zipfile.ZipFile(io.BytesIO(resp.content)) as zf:
        doc_xml = zf.read("word/document.xml")
    root = ET.fromstring(doc_xml)
    ns = {"w": "http://schemas.openxmlformats.org/wordprocessingml/2006/main"}
    full_text = "\n".join(t.text or "" for t in root.findall(".//w:t", ns))
    assert "Patient: Low BP Patient" in full_text
    assert "BP: 88/58 mmHg (Low / Hypotensive)" in full_text
    assert "Penicillin Allergy" in full_text
    assert "NEWS2" not in full_text


def test_persistent_history_crud_isolated(tmp_path: Path) -> None:
    history_file = tmp_path / "consultation_history.json"
    client = TestClient(create_app(history_file=history_file))

    assert client.get("/history").json() == []

    saved = client.post(
        "/history",
        json={
            "patient_name": "O'Brien",
            "primary_disease": "Myocardial Infarction (Heart Attack)",
            "primary_probability": 0.94,
            "urgency": "Critical",
            "specialist": "Cardiologist / Emergency Medicine",
            "symptoms": ["chest_pain", "breathlessness", "sweating"],
            "absent_symptoms": ["vomiting"],
            "vitals": {"bp_sys": 155, "bp_dia": 95},
            "demographics": {"name": "O'Brien", "age": 66, "sex": "male", "comorbidities": ["diabetes"]},
            "chronology": {"onset": "hyperacute_sudden", "duration": "20 min"},
            "allergies": ["aspirin_nsaid"],
            "contraindications": [],
        },
    )
    assert saved.status_code == 200
    rec = saved.json()
    assert rec["id"].startswith("REC-")
    assert rec["patient_name"] == "O'Brien"

    listed = client.get("/history").json()
    assert len(listed) == 1
    assert listed[0]["id"] == rec["id"]

    deleted = client.delete(f"/history/{rec['id']}")
    assert deleted.status_code == 200
    assert client.get("/history").json() == []


def test_transcribe_endpoint_validates_empty_and_returns_sentence(monkeypatch) -> None:
    from domain.ml.voice_transcriber import TranscriptionResult

    client = TestClient(create_app())

    empty_resp = client.post(
        "/transcribe",
        files={"file": ("empty.webm", b"", "audio/webm")},
    )
    assert empty_resp.status_code == 400

    monkeypatch.setattr(
        "application.app.transcribe_audio_bytes",
        lambda audio_bytes, **kwargs: TranscriptionResult(
            transcript="I have chest pain and shortness of breath.",
            mode="faster_whisper:base.en",
            language="en",
            note="Transcribed offline using faster-whisper (base.en, CPU INT8).",
        ),
    )

    ok_resp = client.post(
        "/transcribe",
        files={"file": ("clip.webm", b"FAKEAUDIOBYTES", "audio/webm")},
        data={"engine": "auto"},
    )
    assert ok_resp.status_code == 200
    body = ok_resp.json()
    assert body["transcript"] == "I have chest pain and shortness of breath."
    assert body["mode"] == "faster_whisper:base.en"


def test_single_symptom_chest_pain_calibration_and_negative_evidence() -> None:
    client = TestClient(create_app())

    # Isolated chest pain should not panic immediately to Heart Attack / Critical
    resp = client.post("/predict", json={"symptoms": ["chest_pain"], "top_k": 5})
    assert resp.status_code == 200
    body = resp.json()
    assert body["predictions"][0]["disease"] != "Heart attack"
    assert body["triage"]["urgency"] != "Critical"
    assert len(body["follow_up_symptoms"]) >= 3
    # Diverse follow-ups should span multiple distinct candidate diseases
    favored = {f["favors"] for f in body["follow_up_symptoms"]}
    assert len(favored) >= 2

    # Confirming sweating & breathlessness absent further suppresses Heart attack
    resp_neg = client.post(
        "/predict",
        json={
            "symptoms": ["chest_pain"],
            "absent_symptoms": ["sweating", "breathlessness"],
            "top_k": 5,
        },
    )
    assert resp_neg.status_code == 200
    ha_prob = next(
        (p["probability"] for p in resp_neg.json()["predictions"] if p["disease"] == "Heart attack"),
        0.0,
    )
    assert ha_prob < 0.02

    # Adding a cold symptom cleanly resolves to Common Cold
    resp_cold = client.post(
        "/predict",
        json={"symptoms": ["chest_pain", "runny_nose"], "top_k": 3},
    )
    assert resp_cold.status_code == 200
    assert resp_cold.json()["predictions"][0]["disease"] == "Common Cold"


def test_suggest_followups_endpoint_pre_triage_and_validation() -> None:
    from domain.ml.symptom_aliases import SYMPTOM_DESCRIPTIONS

    client = TestClient(create_app())

    # Every trained symptom key has a dedicated plain-language 1-line description
    all_syms = [s["key"] for s in client.get("/symptoms").json()["symptoms"]]
    missing_desc = [k for k in all_syms if not SYMPTOM_DESCRIPTIONS.get(k)]
    assert missing_desc == []

    resp = client.post(
        "/suggest-followups",
        json={"symptoms": ["chest_pain"], "max_questions": 4},
    )
    assert resp.status_code == 200
    body = resp.json()
    assert body["normalized_symptoms"] == ["chest_pain"]
    assert 2 <= len(body["follow_up_symptoms"]) <= 4
    first_item = body["follow_up_symptoms"][0]
    first_sym = first_item["symptom"]
    assert first_sym != "chest_pain"
    assert first_item["clinical_question"].startswith("Do you also have ")
    assert len(first_item["symptom_description"]) >= 12
    assert first_item["differential_context"] == ""
    assert "helps distinguish" not in first_item["symptom_description"].lower()

    # Marking the first suggested symptom absent excludes it from the next round
    resp2 = client.post(
        "/suggest-followups",
        json={
            "symptoms": ["chest_pain"],
            "absent_symptoms": [first_sym],
            "max_questions": 4,
        },
    )
    assert resp2.status_code == 200
    keys2 = [f["symptom"] for f in resp2.json()["follow_up_symptoms"]]
    assert first_sym not in keys2

    # Validation errors
    assert client.post("/suggest-followups", json={"symptoms": []}).status_code == 422
    assert (
        client.post("/suggest-followups", json={"symptoms": ["laser_eyes"]}).status_code
        == 400
    )


def test_voice_transcriber_mime_resolution_vad_retry_and_empty_fallback(
    monkeypatch,
) -> None:
    from types import SimpleNamespace
    from domain.ml import voice_transcriber as vt

    # 1. Generic octet-stream from Flutter MultipartFile resolves to audio/mp4 for .m4a
    assert vt._resolve_audio_mime_type("recording.m4a", "application/octet-stream") == "audio/mp4"
    assert vt._resolve_audio_mime_type("clip.wav", "") == "audio/wav"
    assert vt._resolve_audio_mime_type("voice.webm", "audio/webm;codecs=opus") == "audio/webm"

    # 2. If Silero VAD strips soft mobile audio, faster-whisper retries once with vad_filter=False
    calls: list[bool] = []

    class _FakeWhisper:
        def transcribe(self, _path: str, **kwargs):
            vad = bool(kwargs.get("vad_filter", True))
            calls.append(vad)
            info = SimpleNamespace(language="en")
            if vad:
                return [], info
            return [SimpleNamespace(text="I have chest pain and sweating")], info

    monkeypatch.setattr(vt, "_get_whisper_model", lambda _size: _FakeWhisper())
    res = vt._transcribe_with_faster_whisper(b"fake-m4a", ".m4a", "base.en")
    assert calls == [True, False]
    assert res.transcript == "I have chest pain and sweating."

    # 3. If faster-whisper still hears nothing on engine='auto', fall back to Gemini Audio with audio/mp4
    captured_mime: list[str] = []

    def _fake_empty_whisper(*_args, **_kwargs):
        return vt.TranscriptionResult(transcript="", mode="faster_whisper:base.en")

    def _fake_gemini(_bytes, mime, _key, **_kwargs):
        captured_mime.append(mime)
        return vt.TranscriptionResult(
            transcript="High fever and cough.",
            mode="gemini_audio:gemini-flash-lite-latest",
        )

    monkeypatch.setattr(vt, "is_local_stt_available", lambda: True)
    monkeypatch.setattr(vt, "_transcribe_with_faster_whisper", _fake_empty_whisper)
    monkeypatch.setattr(vt, "_transcribe_with_gemini_audio", _fake_gemini)
    monkeypatch.setattr(
        vt,
        "resolve_llm_config",
        lambda _prov, _key=None: ("gemini", "fake-key", None, "gemini-flash-lite-latest"),
    )

    fallback_res = vt.transcribe_audio_bytes(
        b"fake-m4a",
        filename="recording.m4a",
        mime_type="application/octet-stream",
        engine="auto",
    )
    assert captured_mime == ["audio/mp4"]
    assert fallback_res.transcript == "High fever and cough."
    assert fallback_res.mode.startswith("gemini_audio:")


def test_export_docx_shows_bp_category_and_medical_history_snapshot() -> None:
    client = TestClient(create_app())
    resp = client.post(
        "/export-docx",
        json={
            "symptoms": ["headache", "dizziness"],
            "patient_name": "Ali Khan",
            "vitals": {"bp_sys": 155, "bp_dia": 95},
            "demographics": {
                "name": "Ali Khan",
                "age": 52,
                "sex": "male",
                "smoking": "active",
                "comorbidities": ["diabetes", "hypertension"],
            },
            "chronology": {"onset": "hyperacute_sudden", "duration": "2 hours"},
            "allergies": ["aspirin_nsaid"],
            "contraindications": ["anticoagulant_use"],
        },
    )
    assert resp.status_code == 200
    with zipfile.ZipFile(io.BytesIO(resp.content)) as zf:
        doc_xml = zf.read("word/document.xml")
    root = ET.fromstring(doc_xml)
    ns = {"w": "http://schemas.openxmlformats.org/wordprocessingml/2006/main"}
    full_text = "\n".join(t.text or "" for t in root.findall(".//w:t", ns))
    assert "BP: 155/95 mmHg (High BP)" in full_text
    assert "Diabetes Mellitus" in full_text
    assert "Hypertension" in full_text
    assert "Active Smoker" in full_text
    assert "Aspirin / NSAID Allergy" in full_text
    assert "Anticoagulant Therapy (Blood Thinners)" in full_text
    assert "Hyperacute / Sudden (Minutes)" in full_text



