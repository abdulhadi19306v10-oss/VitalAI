"""Pydantic request and response schemas for VitalAI FastAPI service."""

from __future__ import annotations

from typing import Any

from pydantic import BaseModel, Field, field_validator

from backend.ml.symptom_aliases import resolve_symptom_key


class SymptomItem(BaseModel):
    """Canonical symptom entry for client search/selection UIs."""

    key: str
    display_name: str
    aliases: list[str] = Field(default_factory=list)
    category: str = "General"


class SymptomsResponse(BaseModel):
    count: int
    symptoms: list[SymptomItem]


class HealthResponse(BaseModel):
    status: str
    model_loaded: bool
    model_type: str | None = None
    alpha: float | None = None
    n_features: int = 0
    n_classes: int = 0
    kb_diseases: int = 0
    llm_translator_configured: bool = False
    llm_provider: str | None = None
    llm_model: str | None = None
    local_stt_available: bool = False


class TranscribeResponse(BaseModel):
    transcript: str
    mode: str
    language: str = "en"
    note: str = ""


class ParseSymptomsRequest(BaseModel):
    """Free-text symptom list or clinical note to translate into canonical keys."""

    text: str = Field(..., min_length=2, max_length=2000)
    provider: str | None = Field(default="auto")
    api_key: str | None = Field(default=None)

    @field_validator("text")
    @classmethod
    def require_non_blank(cls, value: str) -> str:
        trimmed = value.strip()
        if len(trimmed) < 2:
            raise ValueError("Please enter at least one symptom description.")
        return trimmed


class ParseSymptomsResponse(BaseModel):
    matched_symptoms: list[SymptomItem]
    unmapped_terms: list[str]
    negated_terms: list[str]
    mode: str
    note: str


class VitalsInput(BaseModel):
    """Bedside physiological vital signs for NEWS2 evaluation."""

    hr: float | None = Field(default=None, ge=10, le=300)
    bp_sys: float | None = Field(default=None, ge=30, le=320)
    bp_dia: float | None = Field(default=None, ge=15, le=220)
    spo2: float | None = Field(default=None, ge=40, le=100)
    temp: float | None = Field(default=None, ge=25.0, le=45.0)
    rr: float | None = Field(default=None, ge=2, le=90)


class DemographicsInput(BaseModel):
    """Patient demographic profile and chronic comorbidities."""

    name: str = Field(default="", max_length=120)
    age: int | None = Field(default=None, ge=0, le=130)
    sex: str = Field(default="male", max_length=24)
    smoking: str = Field(default="never", max_length=24)
    pregnancy: bool = Field(default=False)
    comorbidities: list[str] = Field(default_factory=list)


class ChronologyInput(BaseModel):
    """Symptom onset cadence and duration."""

    onset: str = Field(default="acute", max_length=40)
    duration: str = Field(default="", max_length=120)


class PredictRequest(BaseModel):
    """Incoming symptom and optional clinical context payload from client applications."""

    symptoms: list[str] = Field(
        ...,
        min_length=1,
        description="List of patient symptom keys (e.g., ['chest_pain', 'sweating']).",
    )
    top_k: int = Field(default=3, ge=1, le=10)
    absent_symptoms: list[str] = Field(default_factory=list)
    vitals: VitalsInput | None = Field(default=None)
    demographics: DemographicsInput | None = Field(default=None)
    chronology: ChronologyInput | None = Field(default=None)
    allergies: list[str] = Field(default_factory=list)
    contraindications: list[str] = Field(default_factory=list)

    @field_validator("symptoms")
    @classmethod
    def normalize_and_require_non_empty(cls, value: list[str]) -> list[str]:
        cleaned: list[str] = []
        seen: set[str] = set()
        for raw in value:
            norm = resolve_symptom_key(raw)
            if norm and norm not in seen:
                seen.add(norm)
                cleaned.append(norm)
        if not cleaned:
            raise ValueError("At least one valid non-empty symptom must be provided.")
        return cleaned

    @field_validator("absent_symptoms")
    @classmethod
    def normalize_absent_symptoms(cls, value: list[str]) -> list[str]:
        cleaned: list[str] = []
        seen: set[str] = set()
        for raw in value:
            norm = resolve_symptom_key(raw)
            if norm and norm not in seen:
                seen.add(norm)
                cleaned.append(norm)
        return cleaned


class ExportDocxRequest(PredictRequest):
    """Request payload for generating a clinician consultation & prescription Word note."""

    patient_name: str = Field(default="", max_length=120)


class SuggestFollowUpsRequest(BaseModel):
    """Lightweight pre-triage request for live follow-up questions as symptoms are selected."""

    symptoms: list[str] = Field(..., min_length=1)
    absent_symptoms: list[str] = Field(default_factory=list)
    max_questions: int = Field(default=4, ge=1, le=6)

    @field_validator("symptoms")
    @classmethod
    def normalize_symptoms(cls, value: list[str]) -> list[str]:
        cleaned: list[str] = []
        seen: set[str] = set()
        for raw in value:
            norm = resolve_symptom_key(raw)
            if norm and norm not in seen:
                seen.add(norm)
                cleaned.append(norm)
        if not cleaned:
            raise ValueError("At least one valid non-empty symptom must be provided.")
        return cleaned

    @field_validator("absent_symptoms")
    @classmethod
    def normalize_absent(cls, value: list[str]) -> list[str]:
        cleaned: list[str] = []
        seen: set[str] = set()
        for raw in value:
            norm = resolve_symptom_key(raw)
            if norm and norm not in seen:
                seen.add(norm)
                cleaned.append(norm)
        return cleaned


class SuggestFollowUpsResponse(BaseModel):
    normalized_symptoms: list[str]
    follow_up_symptoms: list[FollowUpSymptom]
    symptom_count: int
    low_confidence: bool


class News2Summary(BaseModel):
    score: int = 0
    risk_level: str = "Normal Physiological Range"
    tier: str = "LOW"
    alerts: list[str] = Field(default_factory=list)
    has_vitals: bool = False
    has_red_score: bool = False
    parameter_scores: dict[str, int] = Field(default_factory=dict)


class DiseaseCandidate(BaseModel):
    disease: str
    display_name: str
    probability: float
    rank: int
    category: str
    base_urgency: str
    supporting_symptoms: list[str] = Field(default_factory=list)
    missing_hallmarks: list[str] = Field(default_factory=list)
    reasoning_summary: str = ""


class AlternativeCause(BaseModel):
    disease: str
    display_name: str
    probability: float
    base_urgency: str
    matched_symptoms: list[str]
    missing_hallmarks: list[str]
    why_possible: str


class SymptomCauseGroup(BaseModel):
    symptom: str
    display_name: str
    possible_diseases: list[str]


class SymptomContribution(BaseModel):
    symptom: str
    display_name: str
    log_likelihood_lift: float


class FollowUpSymptom(BaseModel):
    symptom: str
    display_name: str
    separation_score: float
    favors: str
    clinical_question: str = ""
    differential_context: str = ""
    symptom_description: str = ""


class UncertaintySummary(BaseModel):
    normalized_entropy: float
    confidence_margin: float
    low_confidence: bool


class TriageOutcome(BaseModel):
    urgency: str
    specialist: str
    category: str
    red_flags: list[str]
    immediate_actions: list[str]
    precautions: list[str]
    warnings: list[str]
    differential_alert: bool
    news2: News2Summary | None = None
    demographic_alerts: list[str] = Field(default_factory=list)
    contraindications: list[str] = Field(default_factory=list)


class InferenceStepOut(BaseModel):
    iteration: int
    rule_name: str
    matched_facts: list[str]
    asserted_facts: list[str]
    explanation: str


class PredictResponse(BaseModel):
    normalized_symptoms: list[str]
    predictions: list[DiseaseCandidate]
    primary_reasoning: str = ""
    alternative_causes: list[AlternativeCause] = Field(default_factory=list)
    symptom_causes: list[SymptomCauseGroup] = Field(default_factory=list)
    uncertainty: UncertaintySummary
    symptom_contributions: list[SymptomContribution]
    follow_up_symptoms: list[FollowUpSymptom]
    triage: TriageOutcome
    inference_trace: list[InferenceStepOut]
    disclaimer: str


class ConsultationRecordIn(BaseModel):
    """Consultation snapshot saved to persistent JSON history."""

    id: str | None = None
    timestamp: str | None = None
    patient_name: str = Field(default="Patient", max_length=120)
    primary_disease: str = Field(..., min_length=1, max_length=160)
    primary_probability: float = Field(default=0.0, ge=0.0, le=1.0)
    urgency: str = Field(default="Low", max_length=24)
    specialist: str = Field(default="General Physician", max_length=160)
    symptoms: list[str] = Field(default_factory=list)
    absent_symptoms: list[str] = Field(default_factory=list)
    vitals: VitalsInput | None = None
    demographics: DemographicsInput | None = None
    chronology: ChronologyInput | None = None
    allergies: list[str] = Field(default_factory=list)
    contraindications: list[str] = Field(default_factory=list)
    news2_score: int = Field(default=0, ge=0)
    news2_tier: str = Field(default="LOW", max_length=24)


class ConsultationRecordOut(ConsultationRecordIn):
    id: str
    timestamp: str


class MetricsResponse(BaseModel):
    report: dict[str, Any]
