import { useGSAP } from '@gsap/react';
import gsap from 'gsap';
import {
  AudioLines,
  ChevronDown,
  ChevronUp,
  ListChecks,
  Loader2,
  Mic,
  Plus,
  Search,
  Sparkles,
  Square,
  Stethoscope,
  X,
  Zap,
} from 'lucide-react';
import { useEffect, useMemo, useRef, useState } from 'react';

import { VoiceDictationController } from '../services/voice';
import type {
  ParseSymptomsResponse,
  SymptomItem,
  TranscribeResponse,
} from '../types/triage';
import { Collapsible, prefersReducedMotion } from './MotionPrimitives';

interface ClinicalPreset {
  title: string;
  keys: string[];
}

const COMMON_CLINICAL_KEYS = [
  'chest_pain',
  'breathlessness',
  'sweating',
  'high_fever',
  'chills',
  'cough',
  'headache',
  'vomiting',
  'nausea',
  'abdominal_pain',
  'yellowish_skin',
  'skin_rash',
  'itching',
  'dizziness',
  'weakness_of_one_body_side',
  'slurred_speech',
];

const FILTER_TABS = [
  'Common',
  'Cardio & Respiratory',
  'GI & Hepatic',
  'Neurological',
  'Skin & Nails',
  'Fever & Systemic',
  'Urinary, Endocrine & Joints',
  'All',
];

const CLINICAL_PRESETS: ClinicalPreset[] = [
  {
    title: 'Cardiac Red Flag (Heart Attack)',
    keys: ['chest_pain', 'breathlessness', 'sweating'],
  },
  {
    title: 'Acute Stroke Alert (Neurological)',
    keys: ['weakness_of_one_body_side', 'altered_sensorium', 'headache'],
  },
  {
    title: 'Pneumonia / Respiratory',
    keys: ['high_fever', 'cough', 'breathlessness', 'chills'],
  },
  {
    title: 'Jaundice Differential (Ambiguous)',
    keys: ['yellowish_skin', 'dark_urine', 'abdominal_pain'],
  },
  {
    title: 'Meningeal Triad (Critical Rule)',
    keys: ['high_fever', 'stiff_neck', 'headache'],
  },
  {
    title: 'Dengue Fever Profile',
    keys: ['high_fever', 'joint_pain', 'pain_behind_the_eyes', 'skin_rash'],
  },
  {
    title: 'Tuberculosis (Isolation Alert)',
    keys: ['cough', 'high_fever', 'blood_in_sputum', 'weight_loss'],
  },
];

type VoiceEngineChoice = 'live' | 'offline';

interface SymptomSelectorProps {
  allSymptoms: SymptomItem[];
  selectedKeys: string[];
  isLoading: boolean;
  isParsing: boolean;
  isTranscribing: boolean;
  canSubmit: boolean;
  lastParseFeedback: ParseSymptomsResponse | null;
  hideInlineSubmit?: boolean;
  onToggleSymptom: (key: string) => void;
  onApplyPreset: (keys: string[]) => void;
  onBulkExtract: (text: string, autoAssess: boolean) => Promise<void>;
  onTranscribeAudio: (
    blob: Blob,
    filename: string,
    engine: string,
  ) => Promise<TranscribeResponse | null>;
  onClearAll: () => void;
  onSubmit: () => void;
}

function formatSpokenSentence(raw: string): string {
  const cleaned = raw.trim().replace(/\s+/g, ' ');
  if (!cleaned) return '';
  const cap = cleaned[0].toUpperCase() + cleaned.slice(1);
  return /[.!?]$/.test(cap) ? cap : `${cap}.`;
}

function formatElapsed(seconds: number): string {
  const m = Math.floor(seconds / 60);
  const s = String(seconds % 60).padStart(2, '0');
  return `${m}:${s}`;
}

export function SymptomSelector({
  allSymptoms,
  selectedKeys,
  isLoading,
  isParsing,
  isTranscribing,
  canSubmit,
  lastParseFeedback,
  hideInlineSubmit = false,
  onToggleSymptom,
  onApplyPreset,
  onBulkExtract,
  onTranscribeAudio,
  onClearAll,
  onSubmit,
}: SymptomSelectorProps) {
  const [query, setQuery] = useState('');
  const [activeFilter, setActiveFilter] = useState('Common');
  const [showPresets, setShowPresets] = useState(false);
  const [showBulkPaste, setShowBulkPaste] = useState(false);
  const [bulkText, setBulkText] = useState('');
  const [autoAssessAfterVoice, setAutoAssessAfterVoice] = useState(false);
  const [isListening, setIsListening] = useState(false);
  const [isStartingVoice, setIsStartingVoice] = useState(false);
  const [voiceStatus, setVoiceStatus] = useState<string | null>(null);
  const [recordSeconds, setRecordSeconds] = useState(0);

  const voiceRef = useRef<VoiceDictationController | null>(null);
  if (voiceRef.current === null) {
    voiceRef.current = new VoiceDictationController();
  }
  const searchInputRef = useRef<HTMLInputElement>(null);
  const presetRef = useRef<HTMLDivElement>(null);
  const presetMenuRef = useRef<HTMLDivElement>(null);
  const chipGridRef = useRef<HTMLDivElement>(null);
  const selectedGridRef = useRef<HTMLDivElement>(null);
  const prevSelectedLenRef = useRef(0);
  const timerRef = useRef<number | null>(null);

  const supportsLive = voiceRef.current.supportsLiveSpeech;
  const supportsRec = voiceRef.current.supportsAudioRecording;
  const [voiceChoice, setVoiceChoice] = useState<VoiceEngineChoice>(() =>
    supportsLive ? 'live' : 'offline',
  );

  useEffect(() => {
    const voice = voiceRef.current;
    return () => {
      if (timerRef.current != null) window.clearInterval(timerRef.current);
      voice?.dispose();
    };
  }, []);

  useEffect(() => {
    if (!showPresets) return;
    const onOutside = (e: MouseEvent) => {
      if (presetRef.current && !presetRef.current.contains(e.target as Node)) {
        setShowPresets(false);
      }
    };
    window.addEventListener('mousedown', onOutside);
    return () => window.removeEventListener('mousedown', onOutside);
  }, [showPresets]);

  useGSAP(
    () => {
      if (!showPresets || !presetMenuRef.current || prefersReducedMotion()) return;
      gsap.fromTo(
        presetMenuRef.current,
        { opacity: 0, scale: 0.95, y: -6, transformOrigin: 'top right' },
        { opacity: 1, scale: 1, y: 0, duration: 0.2, ease: 'power2.out', clearProps: 'transform' },
      );
    },
    { dependencies: [showPresets] },
  );

  useGSAP(
    () => {
      if (!chipGridRef.current || prefersReducedMotion()) return;
      const chips = chipGridRef.current.querySelectorAll('.symptom-chip');
      if (chips.length === 0) return;
      gsap.fromTo(
        chips,
        { opacity: 0, y: 8, scale: 0.97 },
        {
          opacity: 1,
          y: 0,
          scale: 1,
          duration: 0.24,
          stagger: { each: 0.012, amount: 0.18 },
          ease: 'power2.out',
          clearProps: 'transform',
        },
      );
    },
    { scope: chipGridRef, dependencies: [activeFilter, query] },
  );

  useGSAP(
    () => {
      const prevLen = prevSelectedLenRef.current;
      prevSelectedLenRef.current = selectedKeys.length;
      if (selectedKeys.length <= prevLen || !selectedGridRef.current || prefersReducedMotion()) {
        return;
      }
      const chips = selectedGridRef.current.querySelectorAll('.selected-chip');
      const last = chips[chips.length - 1];
      if (last) {
        gsap.fromTo(
          last,
          { opacity: 0, scale: 0.8 },
          { opacity: 1, scale: 1, duration: 0.26, ease: 'back.out(2)', clearProps: 'transform' },
        );
      }
    },
    { scope: selectedGridRef, dependencies: [selectedKeys.length] },
  );

  const selectedSet = useMemo(() => new Set(selectedKeys), [selectedKeys]);
  const symptomByKey = useMemo(() => {
    const map = new Map<string, SymptomItem>();
    for (const s of allSymptoms) map.set(s.key, s);
    return map;
  }, [allSymptoms]);

  const availablePresets = useMemo(
    () => CLINICAL_PRESETS.filter((p) => p.keys.every((k) => symptomByKey.has(k))),
    [symptomByKey],
  );

  const selectedItems = useMemo(
    () =>
      selectedKeys
        .map((k) => symptomByKey.get(k))
        .filter((item): item is SymptomItem => item != null),
    [selectedKeys, symptomByKey],
  );

  const visibleSymptoms = useMemo(() => {
    const trimmed = query.trim().toLowerCase();
    const normQuery = trimmed.replace(/[\s-]+/g, '_');
    const unselected = (s: SymptomItem) => !selectedSet.has(s.key);

    if (trimmed) {
      return allSymptoms
        .filter(
          (s) =>
            unselected(s) &&
            (s.display_name.toLowerCase().includes(trimmed) ||
              s.key.includes(normQuery) ||
              s.aliases.some((a) => a.toLowerCase().includes(trimmed))),
        )
        .slice(0, 36);
    }
    if (activeFilter === 'All') {
      return allSymptoms.filter(unselected);
    }
    if (activeFilter === 'Common') {
      const quick = COMMON_CLINICAL_KEYS.filter(
        (k) => symptomByKey.has(k) && !selectedSet.has(k),
      ).map((k) => symptomByKey.get(k)!);
      return quick.length > 0 ? quick : allSymptoms.filter(unselected).slice(0, 16);
    }
    return allSymptoms.filter((s) => unselected(s) && s.category === activeFilter);
  }, [allSymptoms, query, activeFilter, selectedSet, symptomByKey]);

  const chipLabel = (item: SymptomItem): string => {
    const trimmed = query.trim().toLowerCase();
    if (
      !trimmed ||
      item.display_name.toLowerCase().includes(trimmed) ||
      item.key.includes(trimmed.replace(/[\s-]+/g, '_'))
    ) {
      return item.display_name;
    }
    const matchedAlias = item.aliases.find((a) => a.toLowerCase().includes(trimmed));
    return matchedAlias ? `${item.display_name} (${matchedAlias})` : item.display_name;
  };

  const stopTimer = () => {
    if (timerRef.current != null) {
      window.clearInterval(timerRef.current);
      timerRef.current = null;
    }
  };

  const toggleVoice = async () => {
    const voice = voiceRef.current!;
    if (isStartingVoice) return;

    if (isListening) {
      stopTimer();
      if (voiceChoice === 'live') {
        voice.stopLiveSpeech(false);
        setIsListening(false);
        return;
      }
      setIsListening(false);
      setVoiceStatus('Transcribing voice recording into symptoms...');
      const clip = await voice.stopAudioRecording();
      if (!clip || clip.blob.size === 0) {
        setVoiceStatus('No audio captured. Speak clearly and try again.');
        return;
      }
      try {
        const res = await onTranscribeAudio(clip.blob, clip.filename, 'auto');
        if (!res || !res.transcript.trim()) {
          setVoiceStatus(
            'Could not hear clear speech. Speak closer to the mic and try again.',
          );
          return;
        }
        const sentence = formatSpokenSentence(res.transcript);
        setBulkText(sentence);
        setVoiceStatus('Voice captured — extracting all symptoms...');
        await onBulkExtract(sentence, autoAssessAfterVoice);
        setVoiceStatus(null);
      } catch (err) {
        setVoiceStatus(
          err instanceof Error ? err.message : 'Voice transcription failed.',
        );
      }
      return;
    }

    setShowBulkPaste(true);
    setVoiceStatus(null);

    if (voiceChoice === 'live') {
      setIsListening(true);
      setVoiceStatus('Listening... Speak patient symptoms, then click Stop & Parse.');
      await voice.startLiveSpeech({
        onTranscript: (liveText) => setBulkText(liveText),
        onCompleted: async (finalText) => {
          const sentence = formatSpokenSentence(finalText);
          setIsListening(false);
          if (sentence) {
            setBulkText(sentence);
            setVoiceStatus('Captured sentence — extracting symptoms...');
            await onBulkExtract(sentence, autoAssessAfterVoice);
            setVoiceStatus(null);
          } else {
            setVoiceStatus(
              'No speech detected. Try again or switch to Offline Voice.',
            );
          }
        },
        onError: (err) => {
          setIsListening(false);
          setVoiceStatus(err);
        },
      });
    } else {
      setIsStartingVoice(true);
      setVoiceStatus('Starting microphone...');
      let startErr: string | null = null;
      const started = await voice.startAudioRecording((err) => {
        startErr = err;
      });
      setIsStartingVoice(false);
      if (!started) {
        setIsListening(false);
        setVoiceStatus(startErr ?? 'Could not start microphone recording.');
        return;
      }
      setIsListening(true);
      setRecordSeconds(0);
      setVoiceStatus(
        'Recording... Speak all symptoms clearly, then click Stop & Extract.',
      );
      stopTimer();
      timerRef.current = window.setInterval(() => {
        setRecordSeconds((s) => s + 1);
      }, 1000);
    }
  };

  const handleSearchKeyDown = (e: React.KeyboardEvent<HTMLInputElement>) => {
    if (e.key === 'Escape' && query) {
      e.preventDefault();
      setQuery('');
      return;
    }
    if (e.key === 'Enter' && (e.ctrlKey || e.metaKey)) {
      e.preventDefault();
      if (canSubmit && !isLoading) onSubmit();
      return;
    }
    if (e.key === 'Enter') {
      e.preventDefault();
      if (query.trim() && visibleSymptoms.length > 0) {
        onToggleSymptom(visibleSymptoms[0].key);
        setQuery('');
        searchInputRef.current?.focus();
      } else if (canSubmit && !isLoading) {
        onSubmit();
      }
    }
  };

  return (
    <section className="vital-card p-3.5 sm:p-5">
      {/* Header row */}
      <div className="mb-3 flex items-center justify-between gap-2">
        <div className="flex min-w-0 items-center gap-2">
          <span
            className="h-[18px] w-1 shrink-0 rounded-full"
            style={{ backgroundColor: 'var(--primary)' }}
          />
          <h2 className="truncate text-base font-bold">Patient Symptoms</h2>
        </div>
        <div className="flex shrink-0 items-center gap-2">
          {availablePresets.length > 0 && (
            <div ref={presetRef} className="relative">
              <button
                type="button"
                onClick={() => setShowPresets((p) => !p)}
                className="inline-flex items-center gap-1 rounded-lg px-2.5 py-1 text-xs font-bold transition"
                style={{
                  backgroundColor:
                    'color-mix(in srgb, var(--primary-container) 75%, transparent)',
                  color: 'var(--primary)',
                }}
              >
                <Zap className="h-3.5 w-3.5" />
                Presets
              </button>
              {showPresets && (
                <div
                  ref={presetMenuRef}
                  className="absolute right-0 z-20 mt-1.5 w-72 overflow-hidden rounded-xl border shadow-xl"
                  style={{
                    backgroundColor: 'var(--surface)',
                    borderColor: 'var(--border)',
                  }}
                >
                  {availablePresets.map((preset) => (
                    <button
                      key={preset.title}
                      type="button"
                      onClick={() => {
                        setShowPresets(false);
                        onApplyPreset(preset.keys);
                      }}
                      className="block w-full px-3.5 py-2.5 text-left text-xs font-medium transition hover:bg-[var(--surface-container)]"
                      style={{ color: 'var(--text)' }}
                    >
                      {preset.title}
                    </button>
                  ))}
                </div>
              )}
            </div>
          )}
          <span
            className="hidden text-xs sm:inline"
            style={{ color: 'var(--text-muted)' }}
          >
            {allSymptoms.length} indexed
          </span>
        </div>
      </div>

      {/* Search bar */}
      <div className="relative mb-2.5">
        <Search
          className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2"
          style={{ color: 'var(--text-muted)' }}
        />
        <input
          ref={searchInputRef}
          type="text"
          value={query}
          onChange={(e) => setQuery(e.target.value)}
          onKeyDown={handleSearchKeyDown}
          placeholder="Search symptoms or terms (Enter adds, Ctrl+Enter runs)..."
          className="vital-input w-full py-2.5 pl-9 pr-9 text-sm"
        />
        {query && (
          <button
            type="button"
            onClick={() => setQuery('')}
            aria-label="Clear search"
            className="absolute right-2.5 top-1/2 -translate-y-1/2 rounded p-0.5 hover:bg-[var(--surface-container)]"
            style={{ color: 'var(--text-muted)' }}
          >
            <X className="h-4 w-4" />
          </button>
        )}
      </div>

      {/* Voice + AI Note action strip */}
      <div className="mb-2.5 flex flex-wrap items-center gap-2">
        {(supportsLive || supportsRec) && (
          <>
            <button
              type="button"
              disabled={isTranscribing || isParsing || isStartingVoice}
              onClick={() => void toggleVoice()}
              className="inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 text-xs font-bold transition disabled:opacity-50"
              style={{
                backgroundColor: isListening
                  ? 'var(--danger-bg)'
                  : 'var(--primary-container)',
                color: isListening
                  ? 'var(--danger-text)'
                  : 'var(--primary-on-container)',
              }}
            >
              {isTranscribing ? (
                <Loader2 className="h-3.5 w-3.5 animate-spin" />
              ) : isListening ? (
                <Square className="h-3.5 w-3.5" />
              ) : (
                <Mic className="h-3.5 w-3.5" />
              )}
              {isTranscribing
                ? 'Transcribing...'
                : isListening
                  ? voiceChoice === 'offline'
                    ? `Stop (${formatElapsed(recordSeconds)})`
                    : 'Stop & Parse'
                  : 'Voice Input'}
            </button>

            <button
              type="button"
              disabled={isListening || !supportsLive}
              onClick={() => setVoiceChoice('live')}
              className="rounded-lg border px-2 py-1 text-[11px] font-semibold transition disabled:opacity-45"
              style={{
                borderColor:
                  voiceChoice === 'live' ? 'var(--primary)' : 'var(--border)',
                backgroundColor:
                  voiceChoice === 'live'
                    ? 'var(--primary-container)'
                    : 'var(--surface-low)',
                color:
                  voiceChoice === 'live'
                    ? 'var(--primary-on-container)'
                    : 'var(--text-muted)',
              }}
            >
              Live Voice
            </button>
            <button
              type="button"
              disabled={isListening || !supportsRec}
              onClick={() => setVoiceChoice('offline')}
              className="rounded-lg border px-2 py-1 text-[11px] font-semibold transition disabled:opacity-45"
              style={{
                borderColor:
                  voiceChoice === 'offline' ? 'var(--primary)' : 'var(--border)',
                backgroundColor:
                  voiceChoice === 'offline'
                    ? 'var(--primary-container)'
                    : 'var(--surface-low)',
                color:
                  voiceChoice === 'offline'
                    ? 'var(--primary-on-container)'
                    : 'var(--text-muted)',
              }}
            >
              Offline Voice
            </button>
          </>
        )}

        <button
          type="button"
          onClick={() => setShowBulkPaste((p) => !p)}
          className="inline-flex items-center gap-1 rounded-lg px-2 py-1 text-xs font-semibold transition hover:bg-[var(--surface-container)]"
          style={{ color: 'var(--primary)' }}
        >
          {showBulkPaste ? (
            <ChevronUp className="h-3.5 w-3.5" />
          ) : (
            <Sparkles className="h-3.5 w-3.5" />
          )}
          {showBulkPaste ? 'Hide note' : 'Paste note / bulk list'}
          {showBulkPaste ? null : <ChevronDown className="hidden h-3 w-3 sm:inline" />}
        </button>
      </div>

      {/* Collapsible bulk note / voice transcript panel */}
      <Collapsible open={showBulkPaste}>
        <div className="mb-3 space-y-2">
          {voiceStatus && (
            <div
              className="flex items-center gap-2 rounded-lg border px-2.5 py-1.5 text-xs font-semibold"
              style={{
                backgroundColor: isListening
                  ? 'var(--danger-bg)'
                  : 'var(--secondary-container)',
                borderColor: isListening
                  ? 'var(--danger-border)'
                  : 'var(--secondary)',
                color: isListening
                  ? 'var(--danger-text)'
                  : 'var(--secondary-on-container)',
              }}
            >
              <AudioLines className={`h-3.5 w-3.5 shrink-0 ${isListening ? 'animate-pulse' : ''}`} />
              <span>{voiceStatus}</span>
            </div>
          )}

          <textarea
            value={bulkText}
            onChange={(e) => setBulkText(e.target.value)}
            rows={3}
            placeholder='Speak with Voice Input or paste a clinical note (e.g., "I have chest pain, shortness of breath, sweating, no fever.")'
            className="vital-input w-full resize-y px-3 py-2 text-sm"
          />

          <div className="flex flex-wrap items-center gap-2">
            <button
              type="button"
              disabled={isParsing || bulkText.trim().length < 2}
              onClick={() => void onBulkExtract(bulkText.trim(), false)}
              className="inline-flex items-center gap-1.5 rounded-lg border px-3 py-1.5 text-xs font-semibold transition hover:bg-[var(--surface-container)] disabled:opacity-50"
              style={{ borderColor: 'var(--border)' }}
            >
              <ListChecks className="h-3.5 w-3.5" />
              Extract Chips
            </button>
            <button
              type="button"
              disabled={isParsing || bulkText.trim().length < 2}
              onClick={() => void onBulkExtract(bulkText.trim(), true)}
              className="inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 text-xs font-bold transition disabled:opacity-50"
              style={{
                backgroundColor: 'var(--primary-container)',
                color: 'var(--primary-on-container)',
              }}
            >
              {isParsing ? (
                <Loader2 className="h-3.5 w-3.5 animate-spin" />
              ) : (
                <Sparkles className="h-3.5 w-3.5" />
              )}
              {isParsing ? 'Parsing...' : 'Extract & Assess'}
            </button>
            <label
              className="inline-flex cursor-pointer items-center gap-1.5 rounded-lg border px-2 py-1 text-[11px] font-semibold"
              style={{
                borderColor: autoAssessAfterVoice ? 'var(--primary)' : 'var(--border)',
                backgroundColor: autoAssessAfterVoice
                  ? 'var(--primary-container)'
                  : 'var(--surface-low)',
                color: autoAssessAfterVoice
                  ? 'var(--primary-on-container)'
                  : 'var(--text-muted)',
              }}
            >
              <input
                type="checkbox"
                checked={autoAssessAfterVoice}
                onChange={(e) => setAutoAssessAfterVoice(e.target.checked)}
                className="accent-teal-600"
              />
              Auto-assess voice
            </label>
          </div>

          {lastParseFeedback && (
            <div
              className="rounded-lg border p-2.5 text-xs"
              style={{
                backgroundColor: 'var(--surface-low)',
                borderColor: 'var(--border)',
              }}
            >
              <p className="font-semibold" style={{ color: 'var(--primary)' }}>
                {lastParseFeedback.note}
              </p>
              {lastParseFeedback.unmapped_terms.length > 0 && (
                <p className="mt-1" style={{ color: 'var(--text-muted)' }}>
                  Not in dataset: {lastParseFeedback.unmapped_terms.join(', ')}
                </p>
              )}
              {lastParseFeedback.negated_terms.length > 0 && (
                <p className="mt-0.5" style={{ color: 'var(--text-muted)' }}>
                  Ignored negated: {lastParseFeedback.negated_terms.join(', ')}
                </p>
              )}
            </div>
          )}
        </div>
      </Collapsible>

      {/* Selected chips */}
      <Collapsible open={selectedItems.length > 0}>
        <div className="mb-3 space-y-2">
          <div className="flex items-center justify-between">
            <span
              className="inline-flex items-center rounded-full px-2.5 py-0.5 text-[11px] font-bold"
              style={{
                backgroundColor: 'var(--primary-container)',
                color: 'var(--primary-on-container)',
              }}
            >
              Selected ({selectedItems.length})
            </span>
            <button
              type="button"
              onClick={onClearAll}
              className="text-xs font-semibold transition hover:underline"
              style={{ color: 'var(--primary)' }}
            >
              Clear all
            </button>
          </div>
          <div ref={selectedGridRef} className="flex flex-wrap gap-1.5">
            {selectedItems.map((item) => (
              <button
                key={item.key}
                type="button"
                onClick={() => onToggleSymptom(item.key)}
                className="selected-chip vital-press inline-flex items-center gap-1 rounded-lg border px-2.5 py-1 text-xs font-semibold"
                style={{
                  backgroundColor: 'var(--primary-container)',
                  borderColor: 'var(--primary)',
                  color: 'var(--primary-on-container)',
                }}
              >
                {item.display_name}
                <X className="h-3.5 w-3.5 opacity-80" />
              </button>
            ))}
          </div>
        </div>
      </Collapsible>

      {/* Primary desktop CTA */}
      {!hideInlineSubmit && (
        <button
          type="button"
          disabled={!canSubmit || isLoading}
          onClick={onSubmit}
          className="vital-press mb-4 flex h-12 w-full items-center justify-center gap-2 rounded-xl text-sm font-bold text-white hover:opacity-95 disabled:cursor-not-allowed disabled:opacity-45"
          style={{ backgroundColor: 'var(--primary)' }}
        >
          {isLoading ? (
            <Loader2 className="h-4 w-4 animate-spin" />
          ) : (
            <Stethoscope className="h-4 w-4" />
          )}
          {isLoading ? 'Evaluating...' : 'Assess Triage'}
        </button>
      )}

      <hr className="my-3" style={{ borderColor: 'var(--border)' }} />

      {/* Body-system filter tabs */}
      {!query.trim() && (
        <div className="no-scrollbar mb-2.5 flex gap-1.5 overflow-x-auto pb-0.5 sm:flex-wrap sm:overflow-visible">
          {FILTER_TABS.map((tab) => {
            const current = activeFilter === tab;
            return (
              <button
                key={tab}
                type="button"
                onClick={() => setActiveFilter(tab)}
                className="vital-press shrink-0 rounded-lg border px-2.5 py-1 text-xs font-semibold"
                style={{
                  borderColor: current ? 'var(--primary)' : 'var(--border)',
                  backgroundColor: current
                    ? 'var(--primary-container)'
                    : 'var(--surface-low)',
                  color: current
                    ? 'var(--primary-on-container)'
                    : 'var(--text-muted)',
                }}
              >
                {tab}
              </button>
            );
          })}
        </div>
      )}

      {/* Available symptom chips */}
      <p
        className="mb-2 text-xs font-semibold"
        style={{ color: 'var(--text-muted)' }}
      >
        {query.trim()
          ? `Matching Symptoms (${visibleSymptoms.length})`
          : `${activeFilter} (${visibleSymptoms.length})`}
      </p>

      {visibleSymptoms.length === 0 ? (
        <p className="py-5 text-sm" style={{ color: 'var(--text-muted)' }}>
          {query.trim()
            ? `No unselected symptom matched "${query}".`
            : 'All symptoms in this filter are selected.'}
        </p>
      ) : (
        <div ref={chipGridRef} className="flex flex-wrap gap-1.5 sm:gap-2">
          {visibleSymptoms.map((item) => (
            <button
              key={item.key}
              type="button"
              onClick={() => onToggleSymptom(item.key)}
              className="symptom-chip vital-press inline-flex items-center gap-1 rounded-lg border px-2.5 py-1.5 text-xs font-medium hover:border-[var(--primary)] hover:bg-[var(--surface-container)] sm:text-[13px]"
              style={{
                backgroundColor: 'var(--surface-low)',
                borderColor: 'var(--border)',
                color: 'var(--text)',
              }}
            >
              <Plus className="h-3.5 w-3.5 opacity-70" />
              {chipLabel(item)}
            </button>
          ))}
        </div>
      )}
    </section>
  );
}
