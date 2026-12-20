import {
  hasAnyVitals,
  hasClinicalDemographics,
  hasCustomChronology,
  type ClinicalIntakeData,
  type CompactMetricsResponse,
  type FollowUpSymptom,
  type HealthResponse,
  type ParseSymptomsResponse,
  type PredictResponse,
  type SavedConsultationRecord,
  type SuggestFollowUpsResponse,
  type SymptomItem,
  type SymptomsResponse,
  type TranscribeResponse,
} from '../types/triage';

export class ApiException extends Error {
  statusCode?: number;

  constructor(message: string, statusCode?: number) {
    super(message);
    this.name = 'ApiException';
    this.statusCode = statusCode;
  }
}

async function fetchWithTimeout(
  url: string,
  options: RequestInit = {},
  timeoutMs = 8000,
): Promise<Response> {
  const controller = new AbortController();
  const timer = window.setTimeout(() => controller.abort(), timeoutMs);
  try {
    return await fetch(url, { ...options, signal: controller.signal });
  } catch (err) {
    if (err instanceof DOMException && err.name === 'AbortError') {
      throw new ApiException('Request timed out. Check backend connection.');
    }
    throw err;
  } finally {
    window.clearTimeout(timer);
  }
}

function extractErrorMessage(text: string, fallback: string): string {
  try {
    const parsed = JSON.parse(text) as { detail?: unknown };
    if (typeof parsed.detail === 'string') return parsed.detail;
    if (
      parsed.detail &&
      typeof parsed.detail === 'object' &&
      'message' in parsed.detail &&
      typeof (parsed.detail as { message: unknown }).message === 'string'
    ) {
      return (parsed.detail as { message: string }).message;
    }
  } catch {
    // Non-JSON response body
  }
  return fallback;
}

function buildClinicalPayload(
  symptoms: string[],
  options: {
    topK?: number;
    absentSymptoms?: string[];
    context?: ClinicalIntakeData | null;
  } = {},
): Record<string, unknown> {
  const { topK = 3, absentSymptoms = [], context } = options;
  const body: Record<string, unknown> = {
    symptoms,
    top_k: topK,
  };
  if (absentSymptoms.length > 0) {
    body.absent_symptoms = absentSymptoms;
  }
  if (context) {
    if (hasAnyVitals(context.vitals)) {
      body.vitals = context.vitals;
    }
    if (hasClinicalDemographics(context.demographics)) {
      body.demographics = {
        ...context.demographics,
        name: context.demographics.name.trim(),
      };
    }
    if (hasCustomChronology(context.chronology)) {
      body.chronology = {
        ...context.chronology,
        duration: context.chronology.duration.trim(),
      };
    }
    if (context.allergies.length > 0) {
      body.allergies = context.allergies;
    }
    if (context.contraindications.length > 0) {
      body.contraindications = context.contraindications;
    }
  }
  return body;
}

export class VitalApiClient {
  baseUrl: string;

  constructor(baseUrl = 'http://127.0.0.1:8000') {
    this.baseUrl = baseUrl;
  }

  private url(path: string): string {
    return `${this.baseUrl.trim().replace(/\/+$/, '')}${path}`;
  }

  private async expectJson<T>(res: Response, fallbackError: string): Promise<T> {
    if (!res.ok) {
      const body = await res.text().catch(() => '');
      throw new ApiException(extractErrorMessage(body, fallbackError), res.status);
    }
    return (await res.json()) as T;
  }

  async fetchHealth(): Promise<HealthResponse> {
    const res = await fetchWithTimeout(this.url('/health'), {}, 45000);
    return this.expectJson<HealthResponse>(res, 'Health check failed');
  }

  async fetchSymptoms(): Promise<SymptomItem[]> {
    const res = await fetchWithTimeout(this.url('/symptoms'), {}, 30000);
    const data = await this.expectJson<SymptomsResponse>(
      res,
      'Unable to load symptom catalog',
    );
    return data.symptoms ?? [];
  }

  async predict(
    symptoms: string[],
    options: {
      topK?: number;
      absentSymptoms?: string[];
      context?: ClinicalIntakeData | null;
    } = {},
  ): Promise<PredictResponse> {
    const payload = buildClinicalPayload(symptoms, options);
    const res = await fetchWithTimeout(
      this.url('/predict'),
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      },
      10000,
    );
    return this.expectJson<PredictResponse>(res, 'Prediction request failed');
  }

  async suggestFollowUps(
    symptoms: string[],
    absentSymptoms: string[] = [],
    maxQuestions = 4,
  ): Promise<FollowUpSymptom[]> {
    const res = await fetchWithTimeout(
      this.url('/suggest-followups'),
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          symptoms,
          ...(absentSymptoms.length > 0 ? { absent_symptoms: absentSymptoms } : {}),
          max_questions: maxQuestions,
        }),
      },
      6000,
    );
    const data = await this.expectJson<SuggestFollowUpsResponse>(
      res,
      'Unable to load follow-up questions',
    );
    return data.follow_up_symptoms ?? [];
  }

  async parseSymptoms(
    text: string,
    options: { apiKey?: string; provider?: string } = {},
  ): Promise<ParseSymptomsResponse> {
    const { apiKey, provider = 'auto' } = options;
    const res = await fetchWithTimeout(
      this.url('/parse-symptoms'),
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          text,
          provider,
          ...(apiKey && apiKey.trim().length > 0 ? { api_key: apiKey.trim() } : {}),
        }),
      },
      30000,
    );
    return this.expectJson<ParseSymptomsResponse>(res, 'Unable to parse symptoms');
  }

  async transcribeAudio(
    blob: Blob,
    filename = 'voice_intake.webm',
    options: { engine?: string; apiKey?: string } = {},
  ): Promise<TranscribeResponse> {
    const { engine = 'auto', apiKey } = options;
    const formData = new FormData();
    formData.append('engine', engine);
    formData.append('file', blob, filename);
    if (apiKey && apiKey.trim().length > 0) {
      formData.append('api_key', apiKey.trim());
    }

    const res = await fetchWithTimeout(
      this.url('/transcribe'),
      {
        method: 'POST',
        body: formData,
      },
      90000,
    );
    return this.expectJson<TranscribeResponse>(res, 'Audio transcription failed');
  }

  async exportDocx(
    symptoms: string[],
    options: {
      patientName?: string;
      topK?: number;
      absentSymptoms?: string[];
      context?: ClinicalIntakeData | null;
    } = {},
  ): Promise<Blob> {
    const payload = buildClinicalPayload(symptoms, options);
    payload.patient_name = options.patientName ?? '';

    const res = await fetchWithTimeout(
      this.url('/export-docx'),
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      },
      12000,
    );
    if (!res.ok) {
      const body = await res.text().catch(() => '');
      throw new ApiException(
        extractErrorMessage(body, 'Word report export failed'),
        res.status,
      );
    }
    return await res.blob();
  }

  async fetchHistory(): Promise<SavedConsultationRecord[]> {
    const res = await fetchWithTimeout(this.url('/history'), {}, 6000);
    return this.expectJson<SavedConsultationRecord[]>(
      res,
      'Unable to load consultation history',
    );
  }

  async saveHistory(record: SavedConsultationRecord): Promise<SavedConsultationRecord> {
    const res = await fetchWithTimeout(
      this.url('/history'),
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(record),
      },
      6000,
    );
    return this.expectJson<SavedConsultationRecord>(res, 'Unable to save consultation');
  }

  async deleteHistory(id: string): Promise<void> {
    const res = await fetchWithTimeout(
      this.url(`/history/${encodeURIComponent(id)}`),
      { method: 'DELETE' },
      6000,
    );
    if (!res.ok) {
      const body = await res.text().catch(() => '');
      throw new ApiException(
        extractErrorMessage(body, 'Unable to delete consultation'),
        res.status,
      );
    }
  }

  async fetchMetrics(): Promise<CompactMetricsResponse> {
    const res = await fetchWithTimeout(this.url('/metrics?compact=true'), {}, 6000);
    return this.expectJson<CompactMetricsResponse>(
      res,
      'Unable to load model metrics',
    );
  }
}
