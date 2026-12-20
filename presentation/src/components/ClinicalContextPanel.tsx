import { useGSAP } from '@gsap/react';
import gsap from 'gsap';
import {
  ChevronDown,
  Clock,
  HeartPulse,
  Shield,
  SlidersHorizontal,
  User,
  X,
} from 'lucide-react';
import { useRef, useState } from 'react';

import {
  countActiveIntakeSections,
  hasAnyVitals,
  hasClinicalDemographics,
  hasCustomChronology,
  type ClinicalIntakeData,
} from '../types/triage';
import { computeNews2Preview } from '../utils/news2';
import { Collapsible, prefersReducedMotion } from './MotionPrimitives';

interface ClinicalContextPanelProps {
  value: ClinicalIntakeData;
  onChange: (next: ClinicalIntakeData) => void;
}

const COMORBIDITY_OPTIONS: Array<[string, string]> = [
  ['diabetes', 'Diabetes Mellitus'],
  ['hypertension', 'Hypertension'],
  ['coronary_artery_disease', 'Coronary Artery Disease'],
  ['asthma_copd', 'Asthma / COPD'],
  ['immunocompromised', 'Immunocompromised'],
];

const ALLERGY_OPTIONS: Array<[string, string, boolean]> = [
  ['aspirin_nsaid', 'Aspirin / NSAID Allergy', true],
  ['penicillin', 'Penicillin Allergy', false],
  ['contrast_dye', 'Contrast Dye Allergy', false],
];

const CONTRA_OPTIONS: Array<[string, string, boolean]> = [
  ['active_bleeding', 'Active Bleeding / Hemorrhage', true],
  ['anticoagulant_use', 'Anticoagulant Therapy', false],
  ['peptic_ulcer', 'Peptic Ulcer Disease', false],
];

function newsTierAccent(tier: string): string {
  switch (tier.toUpperCase()) {
    case 'CRITICAL':
      return '#ef4444';
    case 'HIGH':
      return '#f59e0b';
    case 'MODERATE':
      return 'var(--secondary)';
    default:
      return '#10b981';
  }
}

function parseOptionalNumber(raw: string): number | null {
  const trimmed = raw.trim();
  if (!trimmed) return null;
  const parsed = Number(trimmed);
  return Number.isFinite(parsed) ? parsed : null;
}

export function ClinicalContextPanel({ value, onChange }: ClinicalContextPanelProps) {
  const [expanded, setExpanded] = useState(false);
  const [activeTab, setActiveTab] = useState<number>(0);
  const prevTabRef = useRef<number>(0);
  const tabContentRef = useRef<HTMLDivElement>(null);
  const newsPillRef = useRef<HTMLSpanElement>(null);

  const newsPreview = computeNews2Preview(value.vitals);
  const activeCount = countActiveIntakeSections(value);
  const accent = newsTierAccent(newsPreview.tier);

  const selectTab = (next: number) => {
    prevTabRef.current = activeTab;
    setActiveTab(next);
  };

  useGSAP(
    () => {
      if (!expanded || !tabContentRef.current || prefersReducedMotion()) return;
      const dir = activeTab >= prevTabRef.current ? 1 : -1;
      gsap.fromTo(
        tabContentRef.current,
        { opacity: 0, x: dir * 16 },
        { opacity: 1, x: 0, duration: 0.24, ease: 'power2.out', clearProps: 'transform' },
      );
    },
    { dependencies: [activeTab, expanded] },
  );

  useGSAP(
    () => {
      if (!newsPreview.has_vitals || !newsPillRef.current || prefersReducedMotion()) return;
      gsap.fromTo(
        newsPillRef.current,
        { scale: 0.88 },
        { scale: 1, duration: 0.28, ease: 'back.out(2)', clearProps: 'transform' },
      );
    },
    { dependencies: [newsPreview.score, newsPreview.tier, newsPreview.has_vitals] },
  );

  const tabs = [
    {
      label: 'Vitals & NEWS2',
      shortLabel: 'Vitals',
      icon: HeartPulse,
      hasData: hasAnyVitals(value.vitals),
    },
    {
      label: 'Demographics',
      shortLabel: 'Demographics',
      icon: User,
      hasData: hasClinicalDemographics(value.demographics),
    },
    {
      label: 'Chronology',
      shortLabel: 'Chronology',
      icon: Clock,
      hasData: hasCustomChronology(value.chronology),
    },
    {
      label: 'Allergies & Safety',
      shortLabel: 'Safety',
      icon: Shield,
      hasData: value.allergies.length > 0 || value.contraindications.length > 0,
    },
  ];

  const updateVital = (key: keyof ClinicalIntakeData['vitals'], raw: string) => {
    onChange({
      ...value,
      vitals: {
        ...value.vitals,
        [key]: parseOptionalNumber(raw),
      },
    });
  };

  const clearVitals = () => {
    onChange({ ...value, vitals: {} });
  };

  const toggleComorbidity = (key: string) => {
    const exists = value.demographics.comorbidities.includes(key);
    const next = exists
      ? value.demographics.comorbidities.filter((c) => c !== key)
      : [...value.demographics.comorbidities, key];
    onChange({
      ...value,
      demographics: { ...value.demographics, comorbidities: next },
    });
  };

  const toggleList = (listKey: 'allergies' | 'contraindications', key: string) => {
    const current = value[listKey];
    const next = current.includes(key)
      ? current.filter((item) => item !== key)
      : [...current, key];
    onChange({ ...value, [listKey]: next });
  };

  return (
    <section className="vital-card overflow-hidden">
      {/* Header strip */}
      <div className="flex flex-wrap items-center justify-between gap-2 px-3.5 py-2.5 sm:px-4 sm:py-3">
        <button
          type="button"
          onClick={() => setExpanded((prev) => !prev)}
          className="flex min-w-0 flex-1 items-center gap-2 text-left sm:flex-none"
        >
          <SlidersHorizontal className="h-4 w-4 shrink-0" style={{ color: 'var(--primary)' }} />
          <span className="truncate text-sm font-bold">
            <span className="sm:hidden">Bedside Context</span>
            <span className="hidden sm:inline">Bedside Clinical Context</span>
          </span>
          {newsPreview.has_vitals && (
            <span
              ref={newsPillRef}
              className="tabular-nums inline-flex shrink-0 items-center rounded-full border px-2 py-0.5 text-[11px] font-bold"
              style={{
                color: accent,
                backgroundColor: `color-mix(in srgb, ${accent} 14%, transparent)`,
                borderColor: `color-mix(in srgb, ${accent} 42%, transparent)`,
              }}
            >
              NEWS2 {newsPreview.score} ({newsPreview.tier})
            </span>
          )}
          {activeCount > 0 && (
            <span
              className="inline-flex shrink-0 items-center rounded-full px-2 py-0.5 text-[11px] font-bold"
              style={{
                backgroundColor: 'var(--primary-container)',
                color: 'var(--primary-on-container)',
              }}
            >
              {activeCount} active
            </span>
          )}
          {!newsPreview.has_vitals && activeCount === 0 && (
            <span
              className="truncate text-xs sm:hidden"
              style={{ color: 'var(--text-muted)' }}
            >
              Vitals, Age, Allergies
            </span>
          )}
        </button>

        <div className="flex items-center gap-1.5">
          <div className="hidden flex-wrap items-center gap-1.5 sm:flex">
            {tabs.map((tab, idx) => {
              const Icon = tab.icon;
              const isSelected = expanded && activeTab === idx;
              return (
                <button
                  key={tab.label}
                  type="button"
                  onClick={() => {
                    if (isSelected) {
                      setExpanded(false);
                    } else {
                      selectTab(idx);
                      setExpanded(true);
                    }
                  }}
                  className="vital-press inline-flex items-center gap-1.5 rounded-lg border px-2.5 py-1 text-xs font-semibold"
                  style={{
                    borderColor: isSelected ? 'var(--primary)' : 'var(--border)',
                    backgroundColor: isSelected
                      ? 'var(--primary-container)'
                      : 'var(--surface-low)',
                    color: isSelected
                      ? 'var(--primary-on-container)'
                      : tab.hasData
                        ? 'var(--secondary)'
                        : 'var(--text-muted)',
                  }}
                >
                  <Icon className="h-3.5 w-3.5" />
                  {tab.label}
                </button>
              );
            })}
          </div>
          <button
            type="button"
            onClick={() => setExpanded((prev) => !prev)}
            aria-label={expanded ? 'Collapse parameters' : 'Expand parameters'}
            className="inline-flex h-7 w-7 items-center justify-center rounded-lg transition hover:bg-[var(--surface-container)]"
            style={{ color: 'var(--text-muted)' }}
          >
            <ChevronDown
              className={`h-4 w-4 transition-transform duration-200 ${
                expanded ? 'rotate-180' : ''
              }`}
            />
          </button>
        </div>
      </div>

      {/* Collapsible content */}
      <Collapsible open={expanded}>
        <div
          className="border-t"
          style={{ borderColor: 'var(--border)' }}
        >
          {/* Mobile horizontal tab strip */}
          <div className="no-scrollbar flex gap-1.5 overflow-x-auto px-3 pt-3 sm:hidden">
            {tabs.map((tab, idx) => {
              const Icon = tab.icon;
              const isSelected = activeTab === idx;
              return (
                <button
                  key={tab.label}
                  type="button"
                  onClick={() => selectTab(idx)}
                  className="vital-press inline-flex shrink-0 items-center gap-1.5 rounded-lg border px-2.5 py-1 text-xs font-semibold"
                  style={{
                    borderColor: isSelected ? 'var(--primary)' : 'var(--border)',
                    backgroundColor: isSelected
                      ? 'var(--primary-container)'
                      : 'var(--surface-low)',
                    color: isSelected
                      ? 'var(--primary-on-container)'
                      : tab.hasData
                        ? 'var(--secondary)'
                        : 'var(--text-muted)',
                  }}
                >
                  <Icon className="h-3.5 w-3.5" />
                  {tab.shortLabel}
                </button>
              );
            })}
          </div>

          <div ref={tabContentRef} className="p-3.5 sm:p-4">
            {activeTab === 0 && (
              <div className="space-y-3">
                <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-3 md:grid-cols-6">
                  <VitalField
                    label="Heart Rate"
                    placeholder="82"
                    unit="bpm"
                    value={value.vitals.hr}
                    onChange={(v) => updateVital('hr', v)}
                  />
                  <VitalField
                    label="Systolic BP"
                    placeholder="120"
                    unit="mmHg"
                    value={value.vitals.bp_sys}
                    onChange={(v) => updateVital('bp_sys', v)}
                  />
                  <VitalField
                    label="Diastolic BP"
                    placeholder="80"
                    unit="mmHg"
                    value={value.vitals.bp_dia}
                    onChange={(v) => updateVital('bp_dia', v)}
                  />
                  <VitalField
                    label="SpO2"
                    placeholder="98"
                    unit="%"
                    value={value.vitals.spo2}
                    onChange={(v) => updateVital('spo2', v)}
                  />
                  <VitalField
                    label="Temp"
                    placeholder="37.0"
                    unit="°C"
                    step="0.1"
                    value={value.vitals.temp}
                    onChange={(v) => updateVital('temp', v)}
                  />
                  <VitalField
                    label="Resp Rate"
                    placeholder="16"
                    unit="/min"
                    value={value.vitals.rr}
                    onChange={(v) => updateVital('rr', v)}
                  />
                </div>

                <div className="flex flex-wrap items-center gap-2">
                  <div
                    className="min-w-0 flex-1 rounded-lg border px-3 py-2 text-xs"
                    style={{
                      backgroundColor: newsPreview.has_vitals
                        ? `color-mix(in srgb, ${accent} 12%, transparent)`
                        : 'var(--surface-low)',
                      borderColor: newsPreview.has_vitals
                        ? `color-mix(in srgb, ${accent} 40%, transparent)`
                        : 'var(--border)',
                      color: newsPreview.has_vitals ? accent : 'var(--text-muted)',
                      fontWeight: newsPreview.has_vitals ? 600 : 400,
                    }}
                  >
                    {newsPreview.has_vitals
                      ? `NEWS2 Score ${newsPreview.score} • ${newsPreview.risk_level}${
                          newsPreview.alerts.length > 0
                            ? ` — ${newsPreview.alerts.join(', ')}`
                            : ''
                        }`
                      : 'Enter bedside vitals to compute continuous NEWS2 early-warning risk & FOL shock escalation.'}
                  </div>
                  {newsPreview.has_vitals && (
                    <button
                      type="button"
                      onClick={clearVitals}
                      className="inline-flex items-center gap-1 rounded-lg px-2.5 py-1.5 text-xs font-semibold transition hover:bg-[var(--surface-container)]"
                      style={{ color: 'var(--text-muted)' }}
                    >
                      <X className="h-3.5 w-3.5" />
                      Clear
                    </button>
                  )}
                </div>
              </div>
            )}

            {activeTab === 1 && (
              <div className="space-y-3">
                <div className="grid grid-cols-1 gap-2.5 sm:grid-cols-2 md:grid-cols-4">
                  <label className="block space-y-1">
                    <span
                      className="text-[11px] font-semibold"
                      style={{ color: 'var(--text-muted)' }}
                    >
                      Patient Name / ID
                    </span>
                    <input
                      type="text"
                      value={value.demographics.name}
                      onChange={(e) =>
                        onChange({
                          ...value,
                          demographics: { ...value.demographics, name: e.target.value },
                        })
                      }
                      placeholder="e.g. PT-1049 / Jane Doe"
                      className="vital-input w-full px-3 py-2 text-sm"
                    />
                  </label>
                  <label className="block space-y-1">
                    <span
                      className="text-[11px] font-semibold"
                      style={{ color: 'var(--text-muted)' }}
                    >
                      Age (years)
                    </span>
                    <input
                      type="number"
                      min={0}
                      max={130}
                      value={value.demographics.age ?? ''}
                      onChange={(e) => {
                        const num = parseOptionalNumber(e.target.value);
                        onChange({
                          ...value,
                          demographics: {
                            ...value.demographics,
                            age: num != null ? Math.round(num) : null,
                          },
                        });
                      }}
                      placeholder="Years"
                      className="vital-input w-full px-3 py-2 text-sm"
                    />
                  </label>
                  <label className="block space-y-1">
                    <span
                      className="text-[11px] font-semibold"
                      style={{ color: 'var(--text-muted)' }}
                    >
                      Sex
                    </span>
                    <select
                      value={value.demographics.sex}
                      onChange={(e) =>
                        onChange({
                          ...value,
                          demographics: { ...value.demographics, sex: e.target.value },
                        })
                      }
                      className="vital-input w-full px-3 py-2 text-sm"
                    >
                      <option value="male">Male</option>
                      <option value="female">Female</option>
                      <option value="other">Other</option>
                    </select>
                  </label>
                  <label className="block space-y-1">
                    <span
                      className="text-[11px] font-semibold"
                      style={{ color: 'var(--text-muted)' }}
                    >
                      Smoking Status
                    </span>
                    <select
                      value={value.demographics.smoking}
                      onChange={(e) =>
                        onChange({
                          ...value,
                          demographics: { ...value.demographics, smoking: e.target.value },
                        })
                      }
                      className="vital-input w-full px-3 py-2 text-sm"
                    >
                      <option value="never">Non-Smoker</option>
                      <option value="former">Former Smoker</option>
                      <option value="active">Active Smoker</option>
                    </select>
                  </label>
                </div>

                <div>
                  <p
                    className="mb-2 text-xs font-semibold"
                    style={{ color: 'var(--text-muted)' }}
                  >
                    Chronic Comorbidities &amp; Special Clinical States
                  </p>
                  <div className="flex flex-wrap gap-2">
                    {COMORBIDITY_OPTIONS.map(([key, label]) => {
                      const active = value.demographics.comorbidities.includes(key);
                      return (
                        <button
                          key={key}
                          type="button"
                          onClick={() => toggleComorbidity(key)}
                          className="rounded-lg border px-2.5 py-1.5 text-xs font-semibold transition"
                          style={{
                            borderColor: active ? 'var(--primary)' : 'var(--border)',
                            backgroundColor: active
                              ? 'var(--primary-container)'
                              : 'var(--surface-low)',
                            color: active
                              ? 'var(--primary-on-container)'
                              : 'var(--text)',
                          }}
                        >
                          {active ? '✓ ' : ''}
                          {label}
                        </button>
                      );
                    })}
                    <button
                      type="button"
                      onClick={() =>
                        onChange({
                          ...value,
                          demographics: {
                            ...value.demographics,
                            pregnancy: !value.demographics.pregnancy,
                          },
                        })
                      }
                      className="rounded-lg border px-2.5 py-1.5 text-xs font-semibold transition"
                      style={{
                        borderColor: value.demographics.pregnancy
                          ? '#f59e0b'
                          : 'var(--border)',
                        backgroundColor: value.demographics.pregnancy
                          ? 'rgba(245, 158, 11, 0.2)'
                          : 'var(--surface-low)',
                        color: value.demographics.pregnancy
                          ? 'var(--warn)'
                          : 'var(--text)',
                      }}
                    >
                      {value.demographics.pregnancy ? '✓ ' : ''}
                      Pregnant Patient
                    </button>
                  </div>
                </div>
              </div>
            )}

            {activeTab === 2 && (
              <div className="grid grid-cols-1 gap-3 sm:grid-cols-2">
                <label className="block space-y-1">
                  <span
                    className="text-[11px] font-semibold"
                    style={{ color: 'var(--text-muted)' }}
                  >
                    Symptom Onset Speed
                  </span>
                  <select
                    value={value.chronology.onset}
                    onChange={(e) =>
                      onChange({
                        ...value,
                        chronology: { ...value.chronology, onset: e.target.value },
                      })
                    }
                    className="vital-input w-full px-3 py-2 text-sm"
                  >
                    <option value="acute">Acute (Hours to Days)</option>
                    <option value="hyperacute_sudden">
                      Hyperacute / Sudden (Minutes)
                    </option>
                    <option value="subacute">Subacute (1–3 Weeks)</option>
                    <option value="chronic">Chronic (&gt; 1 Month)</option>
                  </select>
                </label>
                <label className="block space-y-1">
                  <span
                    className="text-[11px] font-semibold"
                    style={{ color: 'var(--text-muted)' }}
                  >
                    Duration Description
                  </span>
                  <input
                    type="text"
                    value={value.chronology.duration}
                    onChange={(e) =>
                      onChange({
                        ...value,
                        chronology: { ...value.chronology, duration: e.target.value },
                      })
                    }
                    placeholder="e.g. 45 minutes, 3 days, 2 weeks"
                    className="vital-input w-full px-3 py-2 text-sm"
                  />
                </label>
              </div>
            )}

            {activeTab === 3 && (
              <div className="space-y-3">
                <p className="text-xs" style={{ color: 'var(--text-muted)' }}>
                  Documented allergies &amp; contraindications are audited by FOL Rule
                  R18 against emergency &amp; prescription protocols.
                </p>
                <div className="flex flex-wrap gap-2">
                  {ALLERGY_OPTIONS.map(([key, label, critical]) => {
                    const active = value.allergies.includes(key);
                    return (
                      <button
                        key={key}
                        type="button"
                        onClick={() => toggleList('allergies', key)}
                        className="rounded-lg border px-2.5 py-1.5 text-xs font-semibold transition"
                        style={{
                          borderColor: active
                            ? critical
                              ? 'var(--danger)'
                              : 'var(--primary)'
                            : 'var(--border)',
                          backgroundColor: active
                            ? critical
                              ? 'var(--danger-bg)'
                              : 'var(--primary-container)'
                            : 'var(--surface-low)',
                          color: active
                            ? critical
                              ? 'var(--danger-text)'
                              : 'var(--primary-on-container)'
                            : 'var(--text)',
                        }}
                      >
                        {active ? '✓ ' : ''}
                        {label}
                      </button>
                    );
                  })}
                  {CONTRA_OPTIONS.map(([key, label, critical]) => {
                    const active = value.contraindications.includes(key);
                    return (
                      <button
                        key={key}
                        type="button"
                        onClick={() => toggleList('contraindications', key)}
                        className="rounded-lg border px-2.5 py-1.5 text-xs font-semibold transition"
                        style={{
                          borderColor: active
                            ? critical
                              ? 'var(--danger)'
                              : 'var(--primary)'
                            : 'var(--border)',
                          backgroundColor: active
                            ? critical
                              ? 'var(--danger-bg)'
                              : 'var(--primary-container)'
                            : 'var(--surface-low)',
                          color: active
                            ? critical
                              ? 'var(--danger-text)'
                              : 'var(--primary-on-container)'
                            : 'var(--text)',
                        }}
                      >
                        {active ? '✓ ' : ''}
                        {label}
                      </button>
                    );
                  })}
                </div>
              </div>
            )}
          </div>
        </div>
      </Collapsible>
    </section>
  );
}

interface VitalFieldProps {
  label: string;
  placeholder: string;
  unit: string;
  step?: string;
  value?: number | null;
  onChange: (raw: string) => void;
}

function VitalField({
  label,
  placeholder,
  unit,
  step = '1',
  value,
  onChange,
}: VitalFieldProps) {
  return (
    <label className="block space-y-1">
      <span className="text-[11px] font-semibold" style={{ color: 'var(--text-muted)' }}>
        {label}
      </span>
      <div className="relative">
        <input
          type="number"
          inputMode="decimal"
          step={step}
          value={value ?? ''}
          onChange={(e) => onChange(e.target.value)}
          placeholder={placeholder}
          className="vital-input w-full py-2 pl-2.5 pr-11 text-sm"
        />
        <span
          className="pointer-events-none absolute right-2 top-1/2 -translate-y-1/2 text-[10.5px] font-medium"
          style={{ color: 'var(--text-muted)' }}
        >
          {unit}
        </span>
      </div>
    </label>
  );
}
