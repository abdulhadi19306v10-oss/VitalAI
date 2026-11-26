"""Rule-validation and ML-integration tests for the Forward-Chaining Expert System."""

from __future__ import annotations

import json
from pathlib import Path

import numpy as np
import pytest

from backend.logic.expert_system import ClinicalContext, TriageExpertSystem
from backend.logic.knowledge_base import DISEASE_KB
from backend.logic.news2 import compute_news2
from backend.ml.naive_bayes import PredictionAnalysis, _BaseNaiveBayes

ARTIFACT_DIR = Path("backend/artifacts")


def _make_analysis(
    top_predictions: list[tuple[str, float]],
    entropy: float = 0.25,
    margin: float | None = None,
) -> PredictionAnalysis:
    preds = [
        {"disease": name, "probability": prob, "rank": i + 1}
        for i, (name, prob) in enumerate(top_predictions)
    ]
    if margin is None:
        margin = (
            top_predictions[0][1] - top_predictions[1][1]
            if len(top_predictions) > 1
            else 1.0
        )
    return PredictionAnalysis(
        top_predictions=preds,
        normalized_entropy=entropy,
        confidence_margin=margin,
        symptom_contributions=[],
        discriminating_followups=[],
    )


def test_knowledge_base_covers_all_41_trained_diseases() -> None:
    meta_path = ARTIFACT_DIR / "nb_model_meta.json"
    assert meta_path.exists(), "Trained model metadata missing."
    meta = json.loads(meta_path.read_text(encoding="utf-8"))
    missing = set(meta["classes"]) - set(DISEASE_KB.keys())
    assert not missing, f"Missing diseases in DISEASE_KB: {missing}"


def test_cardiac_red_flag_overrides_benign_ml_prediction() -> None:
    es = TriageExpertSystem()
    analysis = _make_analysis([("GERD", 0.55), ("Heart attack", 0.25)])
    triage = es.evaluate(["chest_pain", "sweating"], analysis)

    assert triage.urgency == "Critical"
    assert "Cardiologist" in triage.specialist
    assert any("Cardiac" in rf for rf in triage.red_flags)
    fired_rules = {step.rule_name for step in triage.inference_trace}
    assert "R2_CardiacRedFlag" in fired_rules
    assert "R14_CriticalEmergencyAction" in fired_rules


def test_stroke_and_meningeal_red_flags() -> None:
    es = TriageExpertSystem()
    stroke_res = es.evaluate(
        ["weakness_of_one_body_side", "slurred_speech"],
        _make_analysis([("Migraine", 0.60), ("Paralysis (brain hemorrhage)", 0.30)]),
    )
    assert stroke_res.urgency == "Critical"
    assert any("Stroke" in rf for rf in stroke_res.red_flags)

    meningeal_res = es.evaluate(
        ["high_fever", "stiff_neck", "headache"],
        _make_analysis([("Typhoid", 0.70), ("Malaria", 0.15)]),
    )
    assert meningeal_res.urgency == "Critical"
    assert any("Meningeal" in rf for rf in meningeal_res.red_flags)


def test_multi_hop_differential_safety_escalates_without_red_flag_symptoms() -> None:
    es = TriageExpertSystem()
    # Low confidence GERD vs plausible Heart attack triggers R8 -> R10 -> R12 -> R14
    analysis = _make_analysis([("GERD", 0.42), ("Heart attack", 0.31)], margin=0.11)
    triage = es.evaluate(["vomiting", "indigestion"], analysis)

    assert triage.differential_alert is True
    assert triage.urgency == "Critical"
    fired_rules = [step.rule_name for step in triage.inference_trace]
    assert "R8_LowConfidenceDifferential" in fired_rules
    assert "R10_HighUrgencyDifferentialSafety" in fired_rules
    assert "R14_CriticalEmergencyAction" in fired_rules


def test_contagious_precaution_and_sparse_input_warning() -> None:
    es = TriageExpertSystem()
    tb_res = es.evaluate(
        ["cough"],
        _make_analysis([("Tuberculosis", 0.92), ("Common Cold", 0.05)]),
    )
    assert tb_res.differential_alert is True
    assert any("1 symptom" in w for w in tb_res.warnings)
    assert any("communicable" in p for p in tb_res.precautions)


def test_end_to_end_real_trained_model_and_expert_system() -> None:
    model = _BaseNaiveBayes.load(ARTIFACT_DIR, prefix="nb_model")
    es = TriageExpertSystem()

    x = np.zeros(len(model.feature_names_), dtype=np.int64)
    symptoms = ["yellowish_skin", "dark_urine", "abdominal_pain"]
    for s in symptoms:
        x[model.feature_names_.index(s)] = 1

    analysis = model.predict_detailed(x, top_k=3)
    triage = es.evaluate(symptoms, analysis)
    assert analysis.top_predictions[0]["disease"] in ("Jaundice", "Hepatitis D", "Chronic cholestasis")
    assert triage.differential_alert is True
    assert triage.urgency in ("High", "Critical")
    assert len(analysis.discriminating_followups) > 0
    assert len(triage.inference_trace) >= 3


def test_news2_continuous_thresholds_and_red_score_escalation() -> None:
    # Decimal gaps like 35.05 / 39.05 must be scored continuously (never drop to 0)
    assert compute_news2({"temp": 35.05}).score == 1
    assert compute_news2({"temp": 39.05}).score == 2

    # Single red-score parameter (score 3) escalates to HIGH tier
    hypothermia = compute_news2({"temp": 34.5})
    assert hypothermia.score == 3
    assert hypothermia.has_red_score is True
    assert hypothermia.tier == "HIGH"

    htn_crisis = compute_news2({"bp_sys": 225})
    assert htn_crisis.score == 3
    assert htn_crisis.tier == "HIGH"

    # Diastolic crisis (>= 120) escalates to CRITICAL
    dia_crisis = compute_news2({"bp_dia": 124})
    assert dia_crisis.tier == "CRITICAL"

    # Aggregate >= 7 triggers CRITICAL
    shock = compute_news2({"hr": 125, "bp_sys": 85, "spo2": 93, "rr": 26})
    assert shock.score == 10
    assert shock.tier == "CRITICAL"


def test_fol_rules_r15_to_r18_bedside_context_and_cardiac_aspirin_precision() -> None:
    es = TriageExpertSystem()

    # 1. R15: Critical NEWS2 overrides Low urgency skin condition AND escalates specialist
    low_analysis = _make_analysis([("Fungal infection", 0.96), ("Acne", 0.02)])
    res_vital = es.evaluate(
        ["itching", "skin_rash", "nodal_skin_eruptions"],
        low_analysis,
        context=ClinicalContext(
            vitals={"hr": 135, "bp_sys": 82, "spo2": 89, "rr": 26},
            chronology={"onset": "acute"},
        ),
    )
    assert res_vital.urgency == "Critical"
    assert res_vital.specialist == "Emergency Medicine / Critical Care"
    assert any("VITAL CRISIS" in rf for rf in res_vital.red_flags)
    assert "R15_VitalSignsNews2Escalation" in {s.rule_name for s in res_vital.inference_trace}

    # 2. R16 + R17 + R18: Stroke + Aspirin allergy must NOT emit cardiology Aspirin substitution
    stroke_analysis = _make_analysis([("Paralysis (brain hemorrhage)", 0.94), ("Migraine", 0.03)])
    res_stroke = es.evaluate(
        ["weakness_of_one_body_side", "altered_sensorium", "headache"],
        stroke_analysis,
        context=ClinicalContext(
            demographics={
                "age": 70,
                "sex": "female",
                "smoking": "active",
                "pregnancy": True,
                "comorbidities": ["hypertension", "asthma_copd", "immunocompromised"],
            },
            chronology={"onset": "hyperacute_sudden", "duration": "20 minutes"},
            allergies=("aspirin_nsaid", "penicillin", "contrast_dye"),
            contraindications=("anticoagulant_use", "peptic_ulcer"),
        ),
    )
    assert res_stroke.urgency == "Critical"
    assert not any("Consult cardiology" in c for c in res_stroke.contraindications)
    assert any("NSAID" in c for c in res_stroke.contraindications)
    assert any("PENICILLIN" in c for c in res_stroke.contraindications)
    assert any("CONTRAST DYE" in c for c in res_stroke.contraindications)
    assert any("ANTICOAGULANT" in c for c in res_stroke.contraindications)
    assert any("PEPTIC ULCER" in c for c in res_stroke.contraindications)
    assert any("HYPERTENSION" in d for d in res_stroke.demographic_alerts)
    assert any("OBSTETRIC" in d for d in res_stroke.demographic_alerts)
    assert any("SMOKING" in d for d in res_stroke.demographic_alerts)

    # 3. Cardiac context + Aspirin allergy MUST emit cardiac antiplatelet substitution alert
    cardiac_analysis = _make_analysis([("Heart attack", 0.94), ("Pneumonia", 0.04)])
    res_cardiac = es.evaluate(
        ["chest_pain", "breathlessness", "sweating"],
        cardiac_analysis,
        context=ClinicalContext(
            demographics={"age": 68, "comorbidities": ["diabetes", "coronary_artery_disease"]},
            allergies=("aspirin_nsaid",),
            contraindications=("active_bleeding",),
        ),
    )
    assert any("CARDIAC PROTOCOL" in c for c in res_cardiac.contraindications)
    assert any("ACTIVE BLEEDING" in c for c in res_cardiac.contraindications)
    assert any("GERIATRIC / DIABETIC" in d for d in res_cardiac.demographic_alerts)
    assert any("KNOWN CAD" in d for d in res_cardiac.demographic_alerts)
