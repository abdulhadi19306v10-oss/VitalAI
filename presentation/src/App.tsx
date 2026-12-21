import { useGSAP } from '@gsap/react';
import gsap from 'gsap';
import {
  ArrowLeft,
  ClipboardList,
  HeartPulse,
  HelpCircle,
  Loader2,
  Stethoscope,
} from 'lucide-react';
import { useCallback, useEffect, useMemo, useRef, useState } from 'react';

import { ClinicalContextPanel } from './components/ClinicalContextPanel';
import { DownloadModal } from './components/DownloadModal';
import { ExportDocxModal } from './components/ExportDocxModal';
import { Header } from './components/Header';
import { HistoryDrawer } from './components/HistoryDrawer';
import { prefersReducedMotion } from './components/MotionPrimitives';
import { SettingsModal } from './components/SettingsModal';
import { SymptomSelector } from './components/SymptomSelector';
import { Toast, type ToastState } from './components/Toast';
import { TriageResultPanel } from './components/TriageResultPanel';
import { VitalApiClient } from './services/api';
import {
  buildPrintableReportHtml,
  downloadBlob,
  formatClipboardSummary,
  printClinicalReport,
} from './services/export';
import {
  cloneIntake,
  createEmptyIntake,
  hasAnyIntakeData,
  type ClinicalIntakeData,
  type FollowUpSymptom,
  type ParseSymptomsResponse,
  type PredictResponse,
  type SavedConsultationRecord,
  type SessionConsultationEntry,
  type SymptomItem,
  type TranscribeResponse,
} from './types/triage';

const STORAGE_API_URL = 'vitalai_api_url';
const STORAGE_THEME = 'vitalai_theme';

function isNativeShell(): boolean {
  if (typeof window === 'undefined') return false;
  const cap = (
    window as unknown as {
      Capacitor?: { isNativePlatform?: () => boolean };
    }
  ).Capacitor;
  const isStandalonePwa =
    (window.navigator as Navigator & { standalone?: boolean }).standalone === true ||
    window.matchMedia?.('(display-mode: standalone)').matches === true;
  return (
    cap?.isNativePlatform?.() === true ||
    '__TAURI_INTERNALS__' in window ||
    isStandalonePwa
  );
}

function getDefaultApiUrl(): string {
  const envUrl = import.meta.env.VITE_API_URL;
  if (typeof envUrl === 'string' && envUrl.trim().length > 0) {
    return envUrl.trim();
  }
  if (typeof window !== 'undefined') {
    const cap = (
      window as unknown as {
        Capacitor?: { isNativePlatform?: () => boolean; getPlatform?: () => string };
      }
    ).Capacitor;
    if (cap?.isNativePlatform?.() === true && cap?.getPlatform?.() === 'android') {
      return 'http://10.0.2.2:8000';
    }
  }
  return 'http://127.0.0.1:8000';
}

export default function App() {
  const [apiUrl, setApiUrl] = useState<string>(() => {
    try {
      return localStorage.getItem(STORAGE_API_URL) || getDefaultApiUrl();
    } catch {
      return getDefaultApiUrl();
    }
  });
  const [sessionApiKey, setSessionApiKey] = useState('');

  const [isDark, setIsDark] = useState<boolean>(() => {
    try {
      const saved = localStorage.getItem(STORAGE_THEME);
      return saved ? saved === 'dark' : true;
    } catch {
      return true;
    }
  });

  const apiClient = useMemo(() => new VitalApiClient(apiUrl), [apiUrl]);

  const [symptoms, setSymptoms] = useState<SymptomItem[]>([]);
  const [selectedKeys, setSelectedKeys] = useState<string[]>([]);
  const [absentKeys, setAbsentKeys] = useState<string[]>([]);
  const [clinicalContext, setClinicalContext] = useState<ClinicalIntakeData>(() =>
    createEmptyIntake(),
  );

  const [sessionHistory, setSessionHistory] = useState<SessionConsultationEntry[]>([]);
  const [savedHistory, setSavedHistory] = useState<SavedConsultationRecord[]>([]);
  const [loadingHistory, setLoadingHistory] = useState(false);
  const [savingHistory, setSavingHistory] = useState(false);

  const [result, setResult] = useState<PredictResponse | null>(null);
  const [liveFollowUps, setLiveFollowUps] = useState<FollowUpSymptom[]>([]);
  const [loadingFollowUps, setLoadingFollowUps] = useState(false);
  const [lastParseFeedback, setLastParseFeedback] =
    useState<ParseSymptomsResponse | null>(null);

  const [loadingCatalog, setLoadingCatalog] = useState(true);
  const [predicting, setPredicting] = useState(false);
  const [parsing, setParsing] = useState(false);
  const [transcribing, setTranscribing] = useState(false);
  const [exporting, setExporting] = useState(false);
  const [connected, setConnected] = useState(false);
  const [errorMessage, setErrorMessage] = useState<string | null>(null);

  const [mobileTab, setMobileTab] = useState<0 | 1>(0);
  const [downloadOpen, setDownloadOpen] = useState(false);
  const [historyOpen, setHistoryOpen] = useState(false);
  const [settingsOpen, setSettingsOpen] = useState(false);
  const [exportModalOpen, setExportModalOpen] = useState(false);
  const [toast, setToast] = useState<ToastState | null>(null);
  const nativeShell = useMemo(() => isNativeShell(), []);

  const followUpSeqRef = useRef(0);
  const toastTimerRef = useRef<number | null>(null);
  const workspaceRef = useRef<HTMLDivElement>(null);
  const mobileBarRef = useRef<HTMLDivElement>(null);
  const prevMobileTabRef = useRef<0 | 1>(0);

  useGSAP(
    () => {
      if (loadingCatalog || !workspaceRef.current || prefersReducedMotion()) return;
      const sections = workspaceRef.current.querySelectorAll('.workspace-reveal');
      if (sections.length === 0) return;
      gsap.fromTo(
        sections,
        { opacity: 0, y: 14 },
        {
          opacity: 1,
          y: 0,
          duration: 0.4,
          stagger: 0.07,
          ease: 'power3.out',
          clearProps: 'transform',
        },
      );
    },
    { scope: workspaceRef, dependencies: [loadingCatalog] },
  );

  useGSAP(
    () => {
      if (loadingCatalog || !workspaceRef.current || prefersReducedMotion()) return;
      if (window.innerWidth >= 640) return;
      const dir = mobileTab >= prevMobileTabRef.current ? 1 : -1;
      prevMobileTabRef.current = mobileTab;
      const target = workspaceRef.current.querySelector(
        mobileTab === 0 ? '.mobile-pane-0' : '.mobile-pane-1',
      );
      if (target) {
        gsap.fromTo(
          target,
          { opacity: 0, x: dir * 24 },
          { opacity: 1, x: 0, duration: 0.28, ease: 'power2.out', clearProps: 'transform' },
        );
      }
    },
    { scope: workspaceRef, dependencies: [mobileTab, loadingCatalog] },
  );

  const showMobileBar = mobileTab === 0 && selectedKeys.length > 0 && !loadingCatalog;
  useGSAP(
    () => {
      if (!showMobileBar || !mobileBarRef.current || prefersReducedMotion()) return;
      gsap.fromTo(
        mobileBarRef.current,
        { opacity: 0, y: 20 },
        { opacity: 1, y: 0, duration: 0.26, ease: 'power3.out', clearProps: 'transform' },
      );
    },
    { dependencies: [showMobileBar] },
  );

  const symptomDisplayByKey = useMemo(() => {
    const map: Record<string, string> = {};
    for (const s of symptoms) map[s.key] = s.display_name;
    return map;
  }, [symptoms]);

  const showToast = useCallback(
    (next: ToastState, durationMs = 3500) => {
      if (toastTimerRef.current != null) {
        window.clearTimeout(toastTimerRef.current);
      }
      setToast(next);
      toastTimerRef.current = window.setTimeout(() => {
        setToast(null);
      }, durationMs);
    },
    [],
  );

  // Sync theme class on <html>
  useEffect(() => {
    const root = document.documentElement;
    if (isDark) {
      root.classList.add('dark');
    } else {
      root.classList.remove('dark');
    }
    try {
      localStorage.setItem(STORAGE_THEME, isDark ? 'dark' : 'light');
    } catch {
      // Ignore storage errors
    }
  }, [isDark]);

  // Global keyboard shortcuts (Esc closes modals/drawers, Ctrl+Enter runs triage)
  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        setDownloadOpen(false);
        setHistoryOpen(false);
        setSettingsOpen(false);
        setExportModalOpen(false);
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, []);

  const loadPersistentHistory = useCallback(async (client: VitalApiClient) => {
    setLoadingHistory(true);
    try {
      const list = await client.fetchHistory();
      setSavedHistory(list);
    } catch {
      // Keep UI responsive if history endpoint is temporarily unreachable
    } finally {
      setLoadingHistory(false);
    }
  }, []);

  const loadInitialCatalog = useCallback(
    async (client: VitalApiClient) => {
      setLoadingCatalog(true);
      setErrorMessage(null);
      try {
        const [health, catalog] = await Promise.all([
          client.fetchHealth(),
          client.fetchSymptoms(),
        ]);
        setConnected(health.model_loaded);
        setSymptoms(catalog);
        setLoadingCatalog(false);
        if (health.model_loaded) {
          void loadPersistentHistory(client);
        }
      } catch {
        setConnected(false);
        setLoadingCatalog(false);
        setErrorMessage(
          `Cannot reach API server at ${client.baseUrl}. Start FastAPI (uvicorn application.app:app) and click Retry.`,
        );
      }
    },
    [loadPersistentHistory],
  );

  useEffect(() => {
    void loadInitialCatalog(apiClient);
  }, [apiClient, loadInitialCatalog]);

  // Keep hosted backend awake while an active browser tab is open
  useEffect(() => {
    if (!connected) return;
    const timer = window.setInterval(() => {
      if (document.visibilityState === 'visible') {
        void apiClient.fetchHealth().catch(() => {
          // Silent keep-alive failure; user sees errors on explicit actions
        });
      }
    }, 10 * 60 * 1000);
    return () => window.clearInterval(timer);
  }, [apiClient, connected]);

  const refreshLiveFollowUps = useCallback(
    async (nextSelected: string[], nextAbsent: string[]) => {
      if (!connected || nextSelected.length === 0) {
        setLiveFollowUps([]);
        setLoadingFollowUps(false);
        return;
      }
      const seq = ++followUpSeqRef.current;
      setLoadingFollowUps(true);
      try {
        const items = await apiClient.suggestFollowUps(nextSelected, nextAbsent);
        if (seq !== followUpSeqRef.current) return;
        setLiveFollowUps(items);
      } catch {
        // Non-fatal preview error
      } finally {
        if (seq === followUpSeqRef.current) {
          setLoadingFollowUps(false);
        }
      }
    },
    [apiClient, connected],
  );

  const runPrediction = useCallback(
    async (
      keysOverride?: string[],
      absentOverride?: string[],
      contextOverride?: ClinicalIntakeData,
    ) => {
      const keys = keysOverride ?? selectedKeys;
      const absent = absentOverride ?? absentKeys;
      const ctx = contextOverride ?? clinicalContext;
      if (keys.length === 0 || !connected) return;

      setPredicting(true);
      setErrorMessage(null);
      try {
        const snapshotKeys = [...keys];
        const snapshotAbsent = [...absent];
        const snapshotCtx = cloneIntake(ctx);
        const response = await apiClient.predict(snapshotKeys, {
          absentSymptoms: snapshotAbsent,
          context: hasAnyIntakeData(snapshotCtx) ? snapshotCtx : null,
        });
        setResult(response);
        setSessionHistory((prev) => {
          const filtered = prev.filter(
            (e) =>
              !(
                e.symptoms.length === snapshotKeys.length &&
                snapshotKeys.every((k) => e.symptoms.includes(k))
              ),
          );
          return [
            {
              timestamp: new Date(),
              symptoms: snapshotKeys,
              absentSymptoms: snapshotAbsent,
              context: snapshotCtx,
              response,
            },
            ...filtered,
          ].slice(0, 6);
        });
        if (window.innerWidth < 640) {
          setMobileTab(1);
          window.scrollTo({ top: 0, behavior: 'smooth' });
        }
      } catch (err) {
        setErrorMessage(err instanceof Error ? err.message : String(err));
      } finally {
        setPredicting(false);
      }
    },
    [apiClient, connected, selectedKeys, absentKeys, clinicalContext],
  );

  const handleToggleSymptom = (key: string) => {
    const exists = selectedKeys.includes(key);
    const nextSelected = exists
      ? selectedKeys.filter((k) => k !== key)
      : [...selectedKeys, key];
    const nextAbsent = exists ? absentKeys : absentKeys.filter((k) => k !== key);
    setSelectedKeys(nextSelected);
    setAbsentKeys(nextAbsent);
    if (nextSelected.length === 0) {
      setLiveFollowUps([]);
    } else if (result == null) {
      void refreshLiveFollowUps(nextSelected, nextAbsent);
    }
  };

  const handleApplyPreset = (keys: string[]) => {
    setSelectedKeys([...keys]);
    setAbsentKeys([]);
    setLastParseFeedback(null);
    if (connected) {
      void runPrediction(keys, []);
    }
  };

  const handleBulkExtract = async (text: string, autoAssess: boolean) => {
    if (!connected) return;
    setParsing(true);
    setErrorMessage(null);
    try {
      const parsed = await apiClient.parseSymptoms(text, {
        apiKey: sessionApiKey,
      });
      setLastParseFeedback(parsed);
      const addedKeys = parsed.matched_symptoms.map((s) => s.key);
      const mergedSelected = Array.from(new Set([...selectedKeys, ...addedKeys]));
      const nextAbsent = absentKeys.filter((k) => !addedKeys.includes(k));
      setSelectedKeys(mergedSelected);
      setAbsentKeys(nextAbsent);

      if (addedKeys.length === 0) {
        showToast({ message: 'No dataset symptoms matched that description.' });
        return;
      }
      showToast({
        message: `Extracted ${addedKeys.length} symptom${addedKeys.length === 1 ? '' : 's'}`,
      });
      if (autoAssess && mergedSelected.length > 0) {
        await runPrediction(mergedSelected, nextAbsent);
      } else if (result == null && mergedSelected.length > 0) {
        await refreshLiveFollowUps(mergedSelected, nextAbsent);
      }
    } catch (err) {
      setErrorMessage(err instanceof Error ? err.message : String(err));
    } finally {
      setParsing(false);
    }
  };

  const handleTranscribeAudio = async (
    blob: Blob,
    filename: string,
    engine: string,
  ): Promise<TranscribeResponse | null> => {
    if (!connected) {
      throw new Error('Not connected to VitalAI API. Click Retry and try again.');
    }
    setTranscribing(true);
    setErrorMessage(null);
    try {
      return await apiClient.transcribeAudio(blob, filename, {
        engine,
        apiKey: sessionApiKey,
      });
    } catch (err) {
      setErrorMessage(`Voice transcription failed: ${err instanceof Error ? err.message : String(err)}`);
      throw err;
    } finally {
      setTranscribing(false);
    }
  };

  const handleClearAllWithUndo = () => {
    if (selectedKeys.length === 0 && result == null && absentKeys.length === 0) return;
    const prevKeys = [...selectedKeys];
    const prevAbsent = [...absentKeys];
    const prevResult = result;
    setSelectedKeys([]);
    setAbsentKeys([]);
    setLiveFollowUps([]);
    setResult(null);
    setLastParseFeedback(null);
    if (window.innerWidth < 640) setMobileTab(0);
    showToast(
      {
        message: `Cleared ${prevKeys.length} symptom(s)`,
        actionLabel: 'Undo',
        onAction: () => {
          setSelectedKeys(prevKeys);
          setAbsentKeys(prevAbsent);
          setResult(prevResult);
        },
      },
      4500,
    );
  };

  const handleAddFollowUpSymptom = (key: string) => {
    if (selectedKeys.includes(key)) return;
    const nextSelected = [...selectedKeys, key];
    const nextAbsent = absentKeys.filter((k) => k !== key);
    setSelectedKeys(nextSelected);
    setAbsentKeys(nextAbsent);
    if (result != null) {
      void runPrediction(nextSelected, nextAbsent);
    } else {
      void refreshLiveFollowUps(nextSelected, nextAbsent);
    }
  };

  const handleMarkAbsent = (key: string) => {
    const nextSelected = selectedKeys.filter((k) => k !== key);
    const nextAbsent = absentKeys.includes(key) ? absentKeys : [...absentKeys, key];
    setSelectedKeys(nextSelected);
    setAbsentKeys(nextAbsent);
    if (nextSelected.length > 0) {
      if (result != null) {
        void runPrediction(nextSelected, nextAbsent);
      } else {
        void refreshLiveFollowUps(nextSelected, nextAbsent);
      }
    }
  };

  const handleRemoveAbsent = (key: string) => {
    const nextAbsent = absentKeys.filter((k) => k !== key);
    setAbsentKeys(nextAbsent);
    if (selectedKeys.length > 0) {
      if (result != null) {
        void runPrediction(selectedKeys, nextAbsent);
      } else {
        void refreshLiveFollowUps(selectedKeys, nextAbsent);
      }
    }
  };

  const handleSaveHistory = async (data: PredictResponse) => {
    const top = data.predictions[0];
    const pName = clinicalContext.demographics.name.trim() || 'Patient';
    const record: SavedConsultationRecord = {
      patient_name: pName,
      primary_disease: top?.display_name ?? 'Unknown',
      primary_probability: top?.probability ?? 0,
      urgency: data.triage.urgency,
      specialist: data.triage.specialist,
      symptoms: data.normalized_symptoms,
      absent_symptoms: [...absentKeys],
      vitals: hasAnyIntakeData(clinicalContext) ? clinicalContext.vitals : null,
      demographics: clinicalContext.demographics,
      chronology: clinicalContext.chronology,
      allergies: [...clinicalContext.allergies],
      contraindications: [...clinicalContext.contraindications],
    };

    setSavingHistory(true);
    try {
      const saved = await apiClient.saveHistory(record);
      setSavedHistory((prev) => [saved, ...prev.filter((r) => r.id !== saved.id)]);
      showToast({
        message: `Saved consultation (${saved.patient_name}) to History`,
      });
    } catch (err) {
      showToast({
        message: `Save failed: ${err instanceof Error ? err.message : String(err)}`,
      });
    } finally {
      setSavingHistory(false);
    }
  };

  // Explicit full-state replacement prevents previous patient vitals from leaking
  const handleRestoreSavedConsultation = (rec: SavedConsultationRecord) => {
    const empty = createEmptyIntake();
    const restoredIntake: ClinicalIntakeData = {
      vitals: rec.vitals ? { ...rec.vitals } : {},
      demographics: rec.demographics
        ? {
            ...empty.demographics,
            ...rec.demographics,
            comorbidities: [...(rec.demographics.comorbidities ?? [])],
          }
        : empty.demographics,
      chronology: rec.chronology
        ? { ...empty.chronology, ...rec.chronology }
        : empty.chronology,
      allergies: [...(rec.allergies ?? [])],
      contraindications: [...(rec.contraindications ?? [])],
    };
    const nextKeys = [...(rec.symptoms ?? [])];
    const nextAbsent = [...(rec.absent_symptoms ?? [])];
    setSelectedKeys(nextKeys);
    setAbsentKeys(nextAbsent);
    setClinicalContext(restoredIntake);
    if (nextKeys.length > 0 && connected) {
      void runPrediction(nextKeys, nextAbsent, restoredIntake);
    }
  };

  const handleDeleteSavedConsultation = async (id: string) => {
    try {
      await apiClient.deleteHistory(id);
      setSavedHistory((prev) => prev.filter((r) => r.id !== id));
    } catch (err) {
      showToast({
        message: `Delete failed: ${err instanceof Error ? err.message : String(err)}`,
      });
    }
  };

  const handleCopySummary = async (data: PredictResponse) => {
    const text = formatClipboardSummary(data, symptomDisplayByKey, clinicalContext);
    try {
      await navigator.clipboard.writeText(text);
      showToast({ message: 'Clinical triage summary copied to clipboard' });
    } catch {
      showToast({ message: 'Unable to copy to clipboard in this browser' });
    }
  };

  const handlePrintReport = (data: PredictResponse) => {
    const html = buildPrintableReportHtml(data, symptomDisplayByKey, clinicalContext);
    const msg = printClinicalReport(html);
    showToast({ message: msg });
  };

  const handleConfirmExportDocx = async (patientName: string) => {
    if (!result) return;
    setExporting(true);
    try {
      const blob = await apiClient.exportDocx(result.normalized_symptoms, {
        patientName,
        absentSymptoms: absentKeys,
        context: hasAnyIntakeData(clinicalContext) ? clinicalContext : null,
      });
      downloadBlob(blob, 'vitalai_consultation_note.docx');
      showToast({ message: 'Downloaded vitalai_consultation_note.docx' });
    } catch (err) {
      showToast({
        message: `Export failed: ${err instanceof Error ? err.message : String(err)}`,
      });
    } finally {
      setExporting(false);
    }
  };

  const handleSaveSettings = (nextUrl: string, nextKey: string) => {
    setSessionApiKey(nextKey);
    const cleaned = nextUrl.trim();
    if (cleaned && cleaned !== apiUrl) {
      setApiUrl(cleaned);
      try {
        localStorage.setItem(STORAGE_API_URL, cleaned);
      } catch {
        // Ignore storage errors
      }
    }
  };

  const hasTriageBadge = result != null || liveFollowUps.length > 0;

  return (
    <div className="min-h-screen flex flex-col">
      <Header
        historyCount={savedHistory.length}
        isDark={isDark}
        showDownload={!nativeShell}
        onOpenDownload={() => setDownloadOpen(true)}
        onOpenHistory={() => {
          setHistoryOpen(true);
          if (connected) void loadPersistentHistory(apiClient);
        }}
        onToggleTheme={() => setIsDark((p) => !p)}
        onOpenSettings={() => setSettingsOpen(true)}
      />

      <main className="mx-auto w-full max-w-[1280px] flex-1 px-3 pb-28 pt-3 sm:px-5 sm:pb-10 sm:pt-4">
        {errorMessage && (
          <div
            role="alert"
            className="mb-3 flex flex-wrap items-center justify-between gap-2 rounded-xl border px-4 py-2.5 text-sm font-medium"
            style={{
              backgroundColor: 'var(--danger-bg)',
              borderColor: 'var(--danger-border)',
              color: 'var(--danger-text)',
            }}
          >
            <span>{errorMessage}</span>
            <button
              type="button"
              onClick={() => void loadInitialCatalog(apiClient)}
              className="rounded-lg border px-3 py-1 text-xs font-bold transition hover:opacity-80"
              style={{ borderColor: 'var(--danger-border)' }}
            >
              Retry
            </button>
          </div>
        )}

        {loadingCatalog ? (
          <div className="flex h-72 flex-col items-center justify-center gap-3">
            <Loader2
              className="h-8 w-8 animate-spin"
              style={{ color: 'var(--primary)' }}
            />
            <p className="text-sm" style={{ color: 'var(--text-muted)' }}>
              Connecting to VitalAI clinical engine...
            </p>
          </div>
        ) : (
          <div ref={workspaceRef} className="space-y-3">
            {/* Desktop / Tablet: always show context panel at top; Mobile: only on Symptoms tab */}
            <div className={`workspace-reveal ${mobileTab === 0 ? 'block' : 'hidden sm:block'}`}>
              <ClinicalContextPanel
                value={clinicalContext}
                onChange={setClinicalContext}
              />
            </div>

            {/* Session Recent strip */}
            {sessionHistory.length > 0 && (
              <div
                className={`no-scrollbar flex items-center gap-2 overflow-x-auto pb-0.5 ${
                  mobileTab === 0 ? 'flex' : 'hidden sm:flex'
                }`}
              >
                <span
                  className="shrink-0 text-xs font-semibold"
                  style={{ color: 'var(--text-muted)' }}
                >
                  Recent:
                </span>
                {sessionHistory.map((entry, idx) => {
                  const top = entry.response.predictions[0];
                  const pct = top ? Math.round(top.probability * 100) : 0;
                  return (
                    <button
                      key={`${top?.disease ?? 'case'}-${idx}`}
                      type="button"
                      onClick={() => {
                        setSelectedKeys([...entry.symptoms]);
                        setAbsentKeys([...entry.absentSymptoms]);
                        setClinicalContext(cloneIntake(entry.context));
                        setResult(entry.response);
                        if (window.innerWidth < 640) setMobileTab(1);
                      }}
                      className="shrink-0 rounded-lg border px-2.5 py-1 text-xs font-medium transition hover:border-[var(--primary)]"
                      style={{
                        backgroundColor: 'var(--surface)',
                        borderColor: 'var(--border)',
                      }}
                    >
                      {top?.disease ?? 'Case'} ({pct}%)
                    </button>
                  );
                })}
              </div>
            )}

            {/* Main 2-column responsive workspace (mobile switches via bottom nav) */}
            <div className="grid grid-cols-1 gap-4 lg:grid-cols-12 lg:items-start">
              <div
                className={`workspace-reveal mobile-pane-0 lg:col-span-5 ${
                  mobileTab === 0 ? 'block' : 'hidden sm:block'
                }`}
              >
                <SymptomSelector
                  allSymptoms={symptoms}
                  selectedKeys={selectedKeys}
                  isLoading={predicting}
                  isParsing={parsing}
                  isTranscribing={transcribing}
                  canSubmit={selectedKeys.length > 0 && connected}
                  lastParseFeedback={lastParseFeedback}
                  hideInlineSubmit={false}
                  onToggleSymptom={handleToggleSymptom}
                  onApplyPreset={handleApplyPreset}
                  onBulkExtract={handleBulkExtract}
                  onTranscribeAudio={handleTranscribeAudio}
                  onClearAll={handleClearAllWithUndo}
                  onSubmit={() => void runPrediction()}
                />
              </div>

              <div
                className={`workspace-reveal mobile-pane-1 lg:col-span-7 ${
                  mobileTab === 1 ? 'block' : 'hidden sm:block'
                }`}
              >
                {/* Mobile back-to-symptoms helper bar */}
                {selectedKeys.length > 0 && (
                  <div className="mb-2 flex items-center justify-between sm:hidden">
                    <button
                      type="button"
                      onClick={() => setMobileTab(0)}
                      className="inline-flex items-center gap-1 text-xs font-bold"
                      style={{ color: 'var(--primary)' }}
                    >
                      <ArrowLeft className="h-3.5 w-3.5" />
                      Symptoms ({selectedKeys.length})
                    </button>
                    {result && (
                      <button
                        type="button"
                        onClick={handleClearAllWithUndo}
                        className="text-xs font-semibold"
                        style={{ color: 'var(--text-muted)' }}
                      >
                        New Case
                      </button>
                    )}
                  </div>
                )}

                <TriageResultPanel
                  result={result}
                  selectedSymptoms={selectedKeys}
                  absentSymptoms={absentKeys}
                  liveFollowUps={liveFollowUps}
                  isLoadingFollowUps={loadingFollowUps}
                  symptomDisplayByKey={symptomDisplayByKey}
                  isExporting={exporting}
                  isSavingHistory={savingHistory}
                  onAddFollowUpSymptom={handleAddFollowUpSymptom}
                  onMarkSymptomAbsent={handleMarkAbsent}
                  onRemoveAbsentSymptom={handleRemoveAbsent}
                  onRunTriageNow={
                    selectedKeys.length > 0 && connected && !predicting
                      ? () => void runPrediction()
                      : undefined
                  }
                  onCopySummary={(d) => void handleCopySummary(d)}
                  onExportWord={() => setExportModalOpen(true)}
                  onSaveHistory={(d) => void handleSaveHistory(d)}
                  onPrintReport={handlePrintReport}
                />

                {!result && selectedKeys.length === 0 && (
                  <div className="mt-4 flex justify-center sm:hidden">
                    <button
                      type="button"
                      onClick={() => setMobileTab(0)}
                      className="inline-flex items-center gap-1.5 rounded-xl px-4 py-2 text-xs font-bold"
                      style={{
                        backgroundColor: 'var(--primary-container)',
                        color: 'var(--primary-on-container)',
                      }}
                    >
                      <ArrowLeft className="h-3.5 w-3.5" />
                      Tap to add symptoms
                    </button>
                  </div>
                )}
              </div>
            </div>
          </div>
        )}
      </main>

      {/* Mobile sticky action bar on Symptoms tab */}
      {showMobileBar && (
        <div
          ref={mobileBarRef}
          className="fixed inset-x-0 bottom-16 z-20 border-t px-3 py-2 sm:hidden"
          style={{
            backgroundColor: 'var(--surface)',
            borderColor: 'var(--border)',
          }}
        >
          <div className="flex items-center gap-2">
            {result == null && (liveFollowUps.length > 0 || loadingFollowUps) && (
              <button
                type="button"
                onClick={() => setMobileTab(1)}
                className="inline-flex h-11 shrink-0 items-center gap-1.5 rounded-xl border px-3 text-xs font-bold"
                style={{
                  borderColor: 'var(--border)',
                  color: 'var(--primary)',
                }}
              >
                {loadingFollowUps ? (
                  <Loader2 className="h-3.5 w-3.5 animate-spin" />
                ) : (
                  <HelpCircle className="h-4 w-4" />
                )}
                Q&amp;A{liveFollowUps.length > 0 ? ` (${liveFollowUps.length})` : ''}
              </button>
            )}
            <button
              type="button"
              disabled={!connected || predicting}
              onClick={() => void runPrediction()}
              className="flex h-11 flex-1 items-center justify-center gap-2 rounded-xl text-sm font-bold text-white disabled:opacity-50"
              style={{ backgroundColor: 'var(--primary)' }}
            >
              {predicting ? (
                <Loader2 className="h-4 w-4 animate-spin" />
              ) : (
                <Stethoscope className="h-4 w-4" />
              )}
              {predicting ? 'Evaluating...' : `Assess Triage (${selectedKeys.length})`}
            </button>
          </div>
        </div>
      )}

      {/* Mobile bottom navigation bar */}
      <nav
        className="pb-safe fixed inset-x-0 bottom-0 z-30 grid h-16 grid-cols-2 border-t sm:hidden"
        style={{
          backgroundColor: 'var(--header)',
          borderColor: 'var(--border)',
        }}
      >
        <button
          type="button"
          onClick={() => setMobileTab(0)}
          className="relative flex flex-col items-center justify-center gap-0.5 text-[11px] font-bold"
          style={{ color: mobileTab === 0 ? 'var(--primary)' : 'var(--text-muted)' }}
        >
          <span className="relative">
            <ClipboardList className="h-5 w-5" />
            {selectedKeys.length > 0 && (
              <span
                className="absolute -right-2.5 -top-1 flex h-4 min-w-4 items-center justify-center rounded-full px-1 text-[9px] font-extrabold text-white"
                style={{ backgroundColor: 'var(--primary)' }}
              >
                {selectedKeys.length}
              </span>
            )}
          </span>
          <span>Symptoms</span>
        </button>

        <button
          type="button"
          onClick={() => setMobileTab(1)}
          className="relative flex flex-col items-center justify-center gap-0.5 text-[11px] font-bold"
          style={{ color: mobileTab === 1 ? 'var(--primary)' : 'var(--text-muted)' }}
        >
          <span className="relative">
            <HeartPulse className="h-5 w-5" />
            {hasTriageBadge && (
              <span
                className="absolute -right-2 -top-1 flex h-4 min-w-4 items-center justify-center rounded-full px-1 text-[9px] font-extrabold text-white"
                style={{ backgroundColor: 'var(--primary)' }}
              >
                {result ? '!' : liveFollowUps.length}
              </span>
            )}
          </span>
          <span>Triage &amp; Q&amp;A</span>
        </button>
      </nav>

      {/* Slide-over drawer & modals */}
      <DownloadModal open={downloadOpen} onClose={() => setDownloadOpen(false)} />

      <HistoryDrawer
        open={historyOpen}
        records={savedHistory}
        isLoading={loadingHistory}
        onClose={() => setHistoryOpen(false)}
        onRefresh={() => void loadPersistentHistory(apiClient)}
        onRestore={handleRestoreSavedConsultation}
        onDelete={(id) => void handleDeleteSavedConsultation(id)}
      />

      <SettingsModal
        open={settingsOpen}
        initialUrl={apiUrl}
        initialApiKey={sessionApiKey}
        onClose={() => setSettingsOpen(false)}
        onSave={handleSaveSettings}
      />

      <ExportDocxModal
        open={exportModalOpen}
        initialName={clinicalContext.demographics.name.trim()}
        onClose={() => setExportModalOpen(false)}
        onConfirm={(name) => void handleConfirmExportDocx(name)}
      />

      <Toast toast={toast} onDismiss={() => setToast(null)} />
    </div>
  );
}
