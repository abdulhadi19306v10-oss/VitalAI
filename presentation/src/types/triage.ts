// Strongly-typed clinical data models matching application/schemas.py 1:1.

export interface SymptomItem {
  key: string;
  display_name: string;
  aliases: string[];
  category: string;
}

export interface SymptomsResponse {
  count: number;
  symptoms: SymptomItem[];
}

export interface HealthResponse {
  status: string;
  model_loaded: boolean;
  model_type: string | null;
  alpha: number | null;
  n_features: number;
  n_classes: number;
  kb_diseases: number;
  llm_translator_configured: boolean;
  llm_provider: string | null;
  llm_model: string | null;
  local_stt_available: boolean;
}

export interface TranscribeResponse {
  transcript: string;
  mode: string;
  language: string;
  note: string;
}

export interface ParseSymptomsResponse {
  matched_symptoms: SymptomItem[];
  unmapped_terms: string[];
  negated_terms: string[];
  mode: string;
  note: string;
}

export interface VitalsInput {
  hr?: number | null;
  bp_sys?: number | null;
  bp_dia?: number | null;
  spo2?: number | null;
  temp?: number | null;
  rr?: number | null;
}

export interface DemographicsInput {
  name: string;
  age?: number | null;
  sex: 'male' | 'female' | 'other' | string;
  smoking: 'never' | 'former' | 'active' | string;
  pregnancy: boolean;
  comorbidities: string[];
}

export interface ChronologyInput {
  onset: 'acute' | 'hyperacute_sudden' | 'subacute' | 'chronic' | string;
  duration: string;
}

export interface ClinicalIntakeData {
  vitals: VitalsInput;
  demographics: DemographicsInput;
  chronology: ChronologyInput;
  allergies: string[];
  contraindications: string[];
}

export interface News2Summary {
  score: number;
  risk_level: string;
  tier: 'LOW' | 'MODERATE' | 'HIGH' | 'CRITICAL' | string;
  alerts: string[];
  has_vitals: boolean;
  has_red_score: boolean;
  parameter_scores: Record<string, number>;
}

export interface DiseaseCandidate {
  disease: string;
  display_name: string;
  probability: number;
  rank: number;
  category: string;
  base_urgency: string;
  supporting_symptoms: string[];
  missing_hallmarks: string[];
  reasoning_summary: string;
}

export interface AlternativeCause {
  disease: string;
  display_name: string;
  probability: number;
  base_urgency: string;
  matched_symptoms: string[];
  missing_hallmarks: string[];
  why_possible: string;
}

export interface SymptomCauseGroup {
  symptom: string;
  display_name: string;
  possible_diseases: string[];
}

export interface SymptomContribution {
  symptom: string;
  display_name: string;
  log_likelihood_lift: number;
}

export interface FollowUpSymptom {
  symptom: string;
  display_name: string;
  separation_score: number;
  favors: string;
  clinical_question: string;
  differential_context: string;
  symptom_description: string;
}

export interface SuggestFollowUpsResponse {
  normalized_symptoms: string[];
  follow_up_symptoms: FollowUpSymptom[];
  symptom_count: number;
  low_confidence: boolean;
}

export interface UncertaintySummary {
  normalized_entropy: number;
  confidence_margin: number;
  low_confidence: boolean;
}

export interface TriageOutcome {
  urgency: string;
  specialist: string;
  category: string;
  red_flags: string[];
  immediate_actions: string[];
  precautions: string[];
  warnings: string[];
  differential_alert: boolean;
  news2: News2Summary | null;
  demographic_alerts: string[];
  contraindications: string[];
}

export interface InferenceStepOut {
  iteration: number;
  rule_name: string;
  matched_facts: string[];
  asserted_facts: string[];
  explanation: string;
}

export interface PredictResponse {
  normalized_symptoms: string[];
  predictions: DiseaseCandidate[];
  primary_reasoning: string;
  alternative_causes: AlternativeCause[];
  symptom_causes: SymptomCauseGroup[];
  uncertainty: UncertaintySummary;
  symptom_contributions: SymptomContribution[];
  follow_up_symptoms: FollowUpSymptom[];
  triage: TriageOutcome;
  inference_trace: InferenceStepOut[];
  disclaimer: string;
}

export interface SavedConsultationRecord {
  id?: string;
  timestamp?: string;
  patient_name: string;
  primary_disease: string;
  primary_probability: number;
  urgency: string;
  specialist: string;
  symptoms: string[];
  absent_symptoms: string[];
  vitals: VitalsInput | null;
  demographics: DemographicsInput | null;
  chronology: ChronologyInput | null;
  allergies: string[];
  contraindications: string[];
  news2_score: number;
  news2_tier: string;
}

export interface SessionConsultationEntry {
  timestamp: Date;
  symptoms: string[];
  absentSymptoms: string[];
  context: ClinicalIntakeData;
  response: PredictResponse;
}

export interface ModelMetricEntry {
  model_name?: string;
  name?: string;
  train_accuracy?: number;
  train_metrics?: { accuracy?: number };
  test_metrics?: { accuracy?: number; macro_f1?: number; log_loss?: number } | null;
  cv_summary?: {
    mean_accuracy?: number;
    mean_log_loss?: number;
    generalization_gap?: number;
  };
  dropout_stress_test?: Record<string, { accuracy?: number }>;
  overfitting_audit?: {
    status?: string;
    train_accuracy?: number;
    cv_error_rate?: number;
    cv_generalization_gap?: number;
    test_error_rate?: number | null;
    dropout_20_error_rate?: number;
    notes?: string[];
  };
  [key: string]: unknown;
}

export interface CompactMetricsResponse {
  dataset_diagnostics: Record<string, unknown>;
  recommended_model?: {
    model_type?: string;
    alpha?: number;
    overfitting_audit?: ModelMetricEntry['overfitting_audit'];
  };
  model_comparison: ModelMetricEntry[];
}

export function createEmptyIntake(): ClinicalIntakeData {
  return {
    vitals: {},
    demographics: {
      name: '',
      age: null,
      sex: 'male',
      smoking: 'never',
      pregnancy: false,
      comorbidities: [],
    },
    chronology: {
      onset: 'acute',
      duration: '',
    },
    allergies: [],
    contraindications: [],
  };
}

export function hasAnyVitals(vitals: VitalsInput | null | undefined): boolean {
  if (!vitals) return false;
  return (
    vitals.hr != null ||
    vitals.bp_sys != null ||
    vitals.bp_dia != null ||
    vitals.spo2 != null ||
    vitals.temp != null ||
    vitals.rr != null
  );
}

export function hasClinicalDemographics(demo: DemographicsInput | null | undefined): boolean {
  if (!demo) return false;
  return (
    demo.name.trim().length > 0 ||
    demo.age != null ||
    demo.smoking !== 'never' ||
    demo.pregnancy ||
    demo.comorbidities.length > 0
  );
}

export function hasCustomChronology(chrono: ChronologyInput | null | undefined): boolean {
  if (!chrono) return false;
  return chrono.onset !== 'acute' || chrono.duration.trim().length > 0;
}

export function hasAnyIntakeData(ctx: ClinicalIntakeData): boolean {
  return (
    hasAnyVitals(ctx.vitals) ||
    hasClinicalDemographics(ctx.demographics) ||
    hasCustomChronology(ctx.chronology) ||
    ctx.allergies.length > 0 ||
    ctx.contraindications.length > 0
  );
}

export function countActiveIntakeSections(ctx: ClinicalIntakeData): number {
  let count = 0;
  if (hasAnyVitals(ctx.vitals)) count++;
  if (hasClinicalDemographics(ctx.demographics)) count++;
  if (hasCustomChronology(ctx.chronology)) count++;
  if (ctx.allergies.length > 0 || ctx.contraindications.length > 0) count++;
  return count;
}

export function cloneIntake(ctx: ClinicalIntakeData): ClinicalIntakeData {
  return {
    vitals: { ...ctx.vitals },
    demographics: {
      ...ctx.demographics,
      comorbidities: [...ctx.demographics.comorbidities],
    },
    chronology: { ...ctx.chronology },
    allergies: [...ctx.allergies],
    contraindications: [...ctx.contraindications],
  };
}
