import { useGSAP } from '@gsap/react';
import gsap from 'gsap';
import {
  ChevronDown,
  Clock,
  Shield,
  SlidersHorizontal,
  User,
} from 'lucide-react';
import { useRef, useState } from 'react';

import {
  countActiveIntakeSections,
  hasClinicalDemographics,
  hasCustomChronology,
  type ClinicalIntakeData,
} from '../types/triage';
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

interface BpPreset {
  id: string;
  label: string;
  sys: number | null;
  dia: number | null;
  tone: 'neutral' | 'ok' | 'warn' | 'danger';
}

const BP_PRESETS: BpPreset[] = [
  { id: 'none', label: 'Not Checked', sys: null, dia: null, tone: 'neutral' },
  { id: 'low', label: 'Low (<90/60)', sys: 88, dia: 58, tone: 'danger' },
  { id: 'normal', label: 'Normal (~120/80)', sys: 120, dia: 80, tone: 'ok' },
  { id: 'elevated', label: 'Elevated (~135/85)', sys: 135, dia: 85, tone: 'warn' },
  { id: 'high', label: 'High (~155/95)', sys: 155, dia: 95, tone: 'danger' },
  { id: 'crisis', label: 'Very High (185/115)', sys: 185, dia: 115, tone: 'danger' },
];

function detectActiveBpPreset(sys?: number | null, dia?: number | null): string {
  if (sys == null && dia == null) return 'none';
  if ((sys != null && sys >= 180) || (dia != null && dia >= 110)) return 'crisis';
  if ((sys != null && sys >= 140) || (dia != null && dia >= 90)) return 'high';
  if ((sys != null && sys >= 125) || (dia != null && dia >= 83)) return 'elevated';
  if ((sys != null && sys < 95) || (dia != null && dia < 62)) return 'low';
  return 'normal';
}

function bpPresetStyle(tone: BpPreset['tone'], active: boolean): React.CSSProperties {
  if (!active) {
    return {
      borderColor: 'var(--border)',
      backgroundColor: 'var(--surface-low)',
      color: 'var(--text)',
    };
  }
  switch (tone) {
    case 'ok':
      return {
        borderColor: 'var(--ok-border)',
        backgroundColor: 'var(--ok-bg)',
        color: 'var(--ok)',
      };
    case 'warn':
      return {
        borderColor: 'var(--warn-border)',
        backgroundColor: 'var(--warn-bg)',
        color: 'var(--warn)',
      };
    case 'danger':
      return {
        borderColor: 'var(--danger)',
        backgroundColor: 'var(--danger-bg)',
        color: 'var(--danger-text)',
      };
    default:
      return {
        borderColor: 'var(--primary)',
        backgroundColor: 'var(--primary-container)',
        color: 'var(--primary-on-container)',
      };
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

  const activeCount = countActiveIntakeSections(value);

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

  const tabs = [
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

  const activeBpPreset = detectActiveBpPreset(value.vitals.bp_sys, value.vitals.bp_dia);
  const hasAnyHistory =
    value.demographics.comorbidities.length > 0 ||
    value.demographics.pregnancy ||
    value.demographics.smoking === 'active' ||
    value.allergies.length > 0 ||
    value.contraindications.length > 0;

  const setBpPreset = (preset: BpPreset) => {
    onChange({
      ...value,
      vitals: {
        ...value.vitals,
        bp_sys: preset.sys,
        bp_dia: preset.dia,
      },
    });
  };

  const clearMedicalHistory = () => {
    onChange({
      ...value,
      demographics: {
        ...value.demographics,
        comorbidities: [],
        pregnancy: false,
        smoking: value.demographics.smoking === 'active' ? 'never' : value.demographics.smoking,
      },
      allergies: [],
      contraindications: [],
    });
  };

  const quickHistoryChipStyle = (active: boolean, tone: 'primary' | 'warn' | 'danger' = 'primary'): React.CSSProperties => {
    if (!active) {
      return {
        borderColor: 'var(--border)',
        backgroundColor: 'var(--surface-low)',
        color: 'var(--text)',
      };
    }
    if (tone === 'danger') {
      return {
        borderColor: 'var(--danger)',
        backgroundColor: 'var(--danger-bg)',
        color: 'var(--danger-text)',
      };
    }
    if (tone === 'warn') {
      return {
        borderColor: '#f59e0b',
        backgroundColor: 'rgba(245, 158, 11, 0.18)',
        color: 'var(--warn)',
      };
    }
    return {
      borderColor: 'var(--primary)',
      backgroundColor: 'var(--primary-container)',
      color: 'var(--primary-on-container)',
    };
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
          {activeCount === 0 && (
            <span
              className="truncate text-xs sm:hidden"
              style={{ color: 'var(--text-muted)' }}
            >
              Age, Chronology, Safety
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

      {/* Always-visible 1-tap BP & Medical History quick questions for doctor's bird's-eye snapshot */}
      <div
        className="space-y-2.5 border-t px-3.5 py-2.5 sm:px-4"
        style={{ borderColor: 'var(--border)' }}
      >
        <div className="flex flex-wrap items-center gap-1.5">
          <span
            className="mr-1 shrink-0 text-[11px] font-bold uppercase tracking-wide"
            style={{ color: 'var(--text-muted)' }}
          >
            BP:
          </span>
          {BP_PRESETS.map((preset) => {
            const active = activeBpPreset === preset.id;
            return (
              <button
                key={preset.id}
                type="button"
                onClick={() => setBpPreset(preset)}
                className="vital-press rounded-lg border px-2 py-1 text-[11.5px] font-semibold"
                style={bpPresetStyle(preset.tone, active)}
              >
                {active && preset.id !== 'none' ? '✓ ' : ''}
                {preset.label}
              </button>
            );
          })}
          {(value.vitals.bp_sys != null || value.vitals.bp_dia != null) && (
            <span
              className="tabular-nums ml-auto rounded-md px-2 py-0.5 text-[11px] font-bold"
              style={{
                backgroundColor: 'var(--surface-container)',
                color: 'var(--text)',
              }}
            >
              {value.vitals.bp_sys ?? '--'}/{value.vitals.bp_dia ?? '--'} mmHg
            </span>
          )}
        </div>

        <div className="flex flex-wrap items-center gap-1.5">
          <span
            className="mr-1 shrink-0 text-[11px] font-bold uppercase tracking-wide"
            style={{ color: 'var(--text-muted)' }}
          >
            History:
          </span>
          <button
            type="button"
            onClick={clearMedicalHistory}
            className="vital-press rounded-lg border px-2 py-1 text-[11.5px] font-semibold"
            style={quickHistoryChipStyle(!hasAnyHistory, 'primary')}
          >
            None
          </button>
          {(
            [
              ['hypertension', 'High BP (Hypertension)'],
              ['diabetes', 'Diabetes'],
              ['coronary_artery_disease', 'Heart Disease'],
              ['asthma_copd', 'Asthma / COPD'],
              ['immunocompromised', 'Immunocompromised'],
            ] as Array<[string, string]>
          ).map(([key, label]) => {
            const active = value.demographics.comorbidities.includes(key);
            return (
              <button
                key={key}
                type="button"
                onClick={() => toggleComorbidity(key)}
                className="vital-press rounded-lg border px-2 py-1 text-[11.5px] font-semibold"
                style={quickHistoryChipStyle(active, 'primary')}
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
            className="vital-press rounded-lg border px-2 py-1 text-[11.5px] font-semibold"
            style={quickHistoryChipStyle(value.demographics.pregnancy, 'warn')}
          >
            {value.demographics.pregnancy ? '✓ ' : ''}
            Pregnant
          </button>
          <button
            type="button"
            onClick={() =>
              onChange({
                ...value,
                demographics: {
                  ...value.demographics,
                  smoking: value.demographics.smoking === 'active' ? 'never' : 'active',
                },
              })
            }
            className="vital-press rounded-lg border px-2 py-1 text-[11.5px] font-semibold"
            style={quickHistoryChipStyle(value.demographics.smoking === 'active', 'warn')}
          >
            {value.demographics.smoking === 'active' ? '✓ ' : ''}
            Active Smoker
          </button>
          <button
            type="button"
            onClick={() => toggleList('allergies', 'aspirin_nsaid')}
            className="vital-press rounded-lg border px-2 py-1 text-[11.5px] font-semibold"
            style={quickHistoryChipStyle(value.allergies.includes('aspirin_nsaid'), 'danger')}
          >
            {value.allergies.includes('aspirin_nsaid') ? '✓ ' : ''}
            Aspirin / NSAID Allergy
          </button>
          <button
            type="button"
            onClick={() => toggleList('allergies', 'penicillin')}
            className="vital-press rounded-lg border px-2 py-1 text-[11.5px] font-semibold"
            style={quickHistoryChipStyle(value.allergies.includes('penicillin'), 'danger')}
          >
            {value.allergies.includes('penicillin') ? '✓ ' : ''}
            Penicillin Allergy
          </button>
          <button
            type="button"
            onClick={() => toggleList('contraindications', 'anticoagulant_use')}
            className="vital-press rounded-lg border px-2 py-1 text-[11.5px] font-semibold"
            style={quickHistoryChipStyle(value.contraindications.includes('anticoagulant_use'), 'danger')}
          >
            {value.contraindications.includes('anticoagulant_use') ? '✓ ' : ''}
            Blood Thinners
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

            {activeTab === 1 && (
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

            {activeTab === 2 && (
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
