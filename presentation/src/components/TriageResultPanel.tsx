import { useGSAP } from '@gsap/react';
import gsap from 'gsap';
import {
  AlertTriangle,
  Ban,
  BookmarkPlus,
  Check,
  CheckCircle2,
  ChevronDown,
  ClipboardList,
  Copy,
  FileText,
  HeartPulse,
  HelpCircle,
  Loader2,
  Printer,
  ShieldAlert,
  Stethoscope,
  UserCheck,
  X,
} from 'lucide-react';
import { useMemo, useRef, useState } from 'react';

import type {
  FollowUpSymptom,
  News2Summary,
  PredictResponse,
} from '../types/triage';
import { Collapsible, CountUp, prefersReducedMotion } from './MotionPrimitives';

interface TriageResultPanelProps {
  result: PredictResponse | null;
  selectedSymptoms: string[];
  absentSymptoms: string[];
  liveFollowUps: FollowUpSymptom[];
  isLoadingFollowUps: boolean;
  symptomDisplayByKey: Record<string, string>;
  isExporting: boolean;
  isSavingHistory: boolean;
  onAddFollowUpSymptom: (key: string) => void;
  onMarkSymptomAbsent: (key: string) => void;
  onRemoveAbsentSymptom: (key: string) => void;
  onRunTriageNow?: () => void;
  onCopySummary: (data: PredictResponse) => void;
  onExportWord: (data: PredictResponse) => void;
  onSaveHistory: (data: PredictResponse) => void;
  onPrintReport: (data: PredictResponse) => void;
}

interface UrgencyStyle {
  badgeBg: string;
  accentText: string;
  cardBg: string;
  border: string;
  Icon: typeof AlertTriangle;
}

function getUrgencyStyle(urgency: string): UrgencyStyle {
  switch (urgency.toLowerCase()) {
    case 'critical':
      return {
        badgeBg: '#dc2626',
        accentText: 'var(--danger-text)',
        cardBg: 'var(--danger-bg)',
        border: 'var(--danger-border)',
        Icon: ShieldAlert,
      };
    case 'high':
      return {
        badgeBg: '#d97706',
        accentText: 'var(--warn)',
        cardBg: 'var(--warn-bg)',
        border: 'var(--warn-border)',
        Icon: AlertTriangle,
      };
    case 'moderate':
      return {
        badgeBg: '#0284c7',
        accentText: 'var(--secondary)',
        cardBg: 'var(--secondary-container)',
        border: 'color-mix(in srgb, var(--secondary) 45%, transparent)',
        Icon: ClipboardList,
      };
    default:
      return {
        badgeBg: '#059669',
        accentText: 'var(--ok)',
        cardBg: 'var(--ok-bg)',
        border: 'var(--ok-border)',
        Icon: CheckCircle2,
      };
  }
}

export function TriageResultPanel({
  result,
  selectedSymptoms,
  absentSymptoms,
  liveFollowUps,
  isLoadingFollowUps,
  symptomDisplayByKey,
  isExporting,
  isSavingHistory,
  onAddFollowUpSymptom,
  onMarkSymptomAbsent,
  onRemoveAbsentSymptom,
  onRunTriageNow,
  onCopySummary,
  onExportWord,
  onSaveHistory,
  onPrintReport,
}: TriageResultPanelProps) {
  const [showOtherCauses, setShowOtherCauses] = useState(false);
  const [showRuleLogic, setShowRuleLogic] = useState(false);
  const resultsRootRef = useRef<HTMLDivElement>(null);

  const keyByDisplayName = useMemo(() => {
    const map: Record<string, string> = {};
    for (const [k, v] of Object.entries(symptomDisplayByKey)) {
      map[v.toLowerCase()] = k;
    }
    return map;
  }, [symptomDisplayByKey]);

  const resultAnimKey = result
    ? `${result.normalized_symptoms.join(',')}_${result.triage.urgency}_${result.triage.news2?.score ?? -1}_${absentSymptoms.length}`
    : '';

  useGSAP(
    () => {
      if (!result || !resultsRootRef.current || prefersReducedMotion()) return;
      const cards = resultsRootRef.current.querySelectorAll('.triage-card-reveal');
      const bars = resultsRootRef.current.querySelectorAll('.prob-bar-fill');

      const tl = gsap.timeline();
      if (cards.length > 0) {
        tl.fromTo(
          cards,
          { opacity: 0, y: 18 },
          {
            opacity: 1,
            y: 0,
            duration: 0.42,
            stagger: 0.065,
            ease: 'power3.out',
            clearProps: 'transform',
          },
        );
      }
      if (bars.length > 0) {
        tl.fromTo(
          bars,
          { scaleX: 0, transformOrigin: 'left center' },
          {
            scaleX: 1,
            duration: 0.65,
            stagger: 0.08,
            ease: 'power3.out',
          },
          0.12,
        );
      }
    },
    { scope: resultsRootRef, dependencies: [resultAnimKey] },
  );

  // Empty state / Pre-triage guided intake
  if (!result) {
    if (selectedSymptoms.length > 0) {
      const selLabels = selectedSymptoms.map((k) => symptomDisplayByKey[k] ?? k);
      return (
        <FollowUpQuestionsCard
          title="Quick Follow-Up Questions"
          subtitle={`Selected: ${selLabels.join(', ')}. Answer a few Yes/No questions to narrow down possibilities before assessing.`}
          badgeLabel="Guided Intake"
          followUps={liveFollowUps}
          absentSymptoms={absentSymptoms}
          symptomDisplayByKey={symptomDisplayByKey}
          needsNarrowing
          isLoading={isLoadingFollowUps}
          onAddSymptom={onAddFollowUpSymptom}
          onMarkAbsent={onMarkSymptomAbsent}
          onRemoveAbsent={onRemoveAbsentSymptom}
          footerAction={
            onRunTriageNow ? (
              <div className="flex justify-end pt-1">
                <button
                  type="button"
                  onClick={onRunTriageNow}
                  className="inline-flex items-center gap-2 rounded-xl px-4 py-2 text-xs font-bold text-white transition hover:opacity-95"
                  style={{ backgroundColor: 'var(--primary)' }}
                >
                  <Stethoscope className="h-4 w-4" />
                  Assess Triage Now
                </button>
              </div>
            ) : undefined
          }
        />
      );
    }

    return (
      <section className="vital-card flex flex-col items-center justify-center px-6 py-12 text-center">
        <div
          className="mb-3.5 rounded-full p-3.5"
          style={{
            backgroundColor:
              'color-mix(in srgb, var(--primary-container) 70%, transparent)',
            color: 'var(--primary)',
          }}
        >
          <HeartPulse className="h-9 w-9" />
        </div>
        <h2 className="text-base font-bold">Ready for Clinical Triage</h2>
        <p
          className="mt-1.5 max-w-sm text-sm"
          style={{ color: 'var(--text-muted)' }}
        >
          Select a symptom or record your voice — guided follow-up questions will
          appear here automatically.
        </p>
      </section>
    );
  }

  const triage = result.triage;
  const uStyle = getUrgencyStyle(triage.urgency);
  const UrgencyIcon = uStyle.Icon;
  const top = result.predictions[0];
  const needsNarrowing =
    result.uncertainty.low_confidence ||
    triage.differential_alert ||
    result.normalized_symptoms.length <= 2;

  return (
    <div
      ref={resultsRootRef}
      key={resultAnimKey}
      className="space-y-3"
    >
      {/* 1. Urgency Banner & Clinical Export Toolbar */}
      <section
        className="triage-card-reveal rounded-[14px] border-[1.5px] p-4 sm:p-5"
        style={{
          backgroundColor: uStyle.cardBg,
          borderColor: uStyle.border,
        }}
      >
        <div className="flex flex-wrap items-center justify-between gap-2">
          <span
            className={`inline-flex items-center gap-1.5 rounded-md px-2.5 py-1 text-xs font-extrabold tracking-wide text-white ${
              triage.urgency.toLowerCase() === 'critical' ? 'vital-critical-pulse' : ''
            }`}
            style={{ backgroundColor: uStyle.badgeBg }}
          >
            <UrgencyIcon className="h-4 w-4" />
            {triage.urgency.toUpperCase()} URGENCY
          </span>
          {top && (
            <span
              className="text-sm font-extrabold"
              style={{ color: uStyle.accentText }}
            >
              <CountUp value={top.probability * 100} decimals={1} suffix="% match" />
            </span>
          )}
        </div>

        {top && (
          <h2 className="mt-3 text-xl font-extrabold sm:text-2xl">
            {top.display_name}
          </h2>
        )}
        <p
          className="mt-1 text-sm font-semibold"
          style={{ color: 'var(--text-muted)' }}
        >
          Refer to: {triage.specialist}
        </p>

        {triage.red_flags.length > 0 && (
          <div
            className="mt-3 flex items-start gap-2 rounded-lg border p-2.5 text-sm font-semibold"
            style={{
              backgroundColor: 'var(--surface)',
              borderColor: uStyle.border,
              color: uStyle.accentText,
            }}
          >
            <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0" />
            <span>Red Flag: {triage.red_flags.join(' • ')}</span>
          </div>
        )}

        {triage.immediate_actions.length > 0 && (
          <div className="mt-3.5">
            <h3 className="text-xs font-bold uppercase tracking-wide">Next Steps</h3>
            <ul className="mt-1.5 space-y-1 text-sm">
              {triage.immediate_actions.slice(0, 4).map((action) => (
                <li key={action} className="flex items-start gap-2">
                  <span
                    className="font-extrabold"
                    style={{ color: uStyle.accentText }}
                  >
                    •
                  </span>
                  <span>{action}</span>
                </li>
              ))}
            </ul>
          </div>
        )}

        {(triage.precautions.length > 0 || triage.warnings.length > 0) && (
          <div className="mt-2.5 space-y-1 text-xs font-medium">
            {triage.precautions.map((p) => (
              <p key={p} style={{ color: 'var(--warn)' }}>
                {p}
              </p>
            ))}
            {triage.warnings.map((w) => (
              <p key={w} style={{ color: 'var(--text-muted)' }}>
                {w}
              </p>
            ))}
          </div>
        )}

        <div className="mt-4 flex flex-wrap gap-2">
          <button
            type="button"
            disabled={isSavingHistory}
            onClick={() => onSaveHistory(result)}
            className="inline-flex items-center gap-1.5 rounded-lg border px-3 py-1.5 text-xs font-semibold transition hover:bg-[var(--surface-container)] disabled:opacity-50"
            style={{
              backgroundColor: 'var(--surface)',
              borderColor: 'var(--border)',
            }}
          >
            {isSavingHistory ? (
              <Loader2 className="h-3.5 w-3.5 animate-spin" />
            ) : (
              <BookmarkPlus className="h-3.5 w-3.5" />
            )}
            <span className="sm:hidden">Save</span>
            <span className="hidden sm:inline">Save History</span>
          </button>

          <button
            type="button"
            onClick={() => onCopySummary(result)}
            className="inline-flex items-center gap-1.5 rounded-lg border px-3 py-1.5 text-xs font-semibold transition hover:bg-[var(--surface-container)]"
            style={{
              backgroundColor: 'var(--surface)',
              borderColor: 'var(--border)',
            }}
          >
            <Copy className="h-3.5 w-3.5" />
            <span className="sm:hidden">Copy</span>
            <span className="hidden sm:inline">Copy Note</span>
          </button>

          <button
            type="button"
            onClick={() => onPrintReport(result)}
            className="inline-flex items-center gap-1.5 rounded-lg border px-3 py-1.5 text-xs font-semibold transition hover:bg-[var(--surface-container)]"
            style={{
              backgroundColor: 'var(--surface)',
              borderColor: 'var(--border)',
            }}
          >
            <Printer className="h-3.5 w-3.5" />
            <span className="sm:hidden">Print</span>
            <span className="hidden sm:inline">Print Report</span>
          </button>

          <button
            type="button"
            disabled={isExporting}
            onClick={() => onExportWord(result)}
            className="inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 text-xs font-bold transition disabled:opacity-50"
            style={{
              backgroundColor: 'var(--primary-container)',
              color: 'var(--primary-on-container)',
            }}
          >
            {isExporting ? (
              <Loader2 className="h-3.5 w-3.5 animate-spin" />
            ) : (
              <FileText className="h-3.5 w-3.5" />
            )}
            {isExporting ? 'Exporting...' : 'Word (.docx)'}
          </button>
        </div>
      </section>

      {/* 2. NEWS2 Early Warning Card */}
      {triage.news2 && triage.news2.has_vitals && (
        <div className="triage-card-reveal">
          <News2Card news2={triage.news2} />
        </div>
      )}

      {/* 3. Contraindications & Demographic Alerts */}
      {(triage.contraindications.length > 0 ||
        triage.demographic_alerts.length > 0) && (
        <div className="triage-card-reveal space-y-2">
          {triage.contraindications.map((msg) => (
            <div
              key={msg}
              className="flex items-start gap-2 rounded-xl border p-3 text-xs font-semibold"
              style={{
                backgroundColor: 'var(--danger-bg)',
                borderColor: 'var(--danger-border)',
                color: 'var(--danger-text)',
              }}
            >
              <Ban className="mt-0.5 h-4 w-4 shrink-0" />
              <span>{msg}</span>
            </div>
          ))}
          {triage.demographic_alerts.map((msg) => (
            <div
              key={msg}
              className="flex items-start gap-2 rounded-xl border p-3 text-xs font-semibold"
              style={{
                backgroundColor: 'var(--warn-bg)',
                borderColor: 'var(--warn-border)',
                color: 'var(--warn)',
              }}
            >
              <UserCheck className="mt-0.5 h-4 w-4 shrink-0" />
              <span>{msg}</span>
            </div>
          ))}
        </div>
      )}

      {/* 4. Post-triage follow-up refinement */}
      {(result.follow_up_symptoms.length > 0 || absentSymptoms.length > 0) && (
        <div className="triage-card-reveal">
          <FollowUpQuestionsCard
            followUps={result.follow_up_symptoms}
            absentSymptoms={absentSymptoms}
            symptomDisplayByKey={symptomDisplayByKey}
            needsNarrowing={needsNarrowing}
            onAddSymptom={onAddFollowUpSymptom}
            onMarkAbsent={onMarkSymptomAbsent}
            onRemoveAbsent={onRemoveAbsentSymptom}
          />
        </div>
      )}

      {/* 5. Top Differential Possibilities */}
      <section className="triage-card-reveal vital-card p-3.5 sm:p-5">
        <h3 className="text-sm font-bold">Top Differential Possibilities</h3>
        {result.primary_reasoning && (
          <p
            className="mt-1 hidden text-xs sm:block"
            style={{ color: 'var(--text-muted)' }}
          >
            {result.primary_reasoning}
          </p>
        )}

        <div className="mt-3 space-y-2.5">
          {result.predictions.map((cand) => {
            const pct = Math.min(100, Math.max(0, cand.probability * 100));
            const isPrimary = cand.rank === 1;
            return (
              <div
                key={cand.disease}
                className="rounded-xl border p-3"
                style={{
                  backgroundColor: isPrimary
                    ? 'color-mix(in srgb, var(--primary-container) 32%, transparent)'
                    : 'var(--surface-low)',
                  borderColor: isPrimary
                    ? 'color-mix(in srgb, var(--primary) 50%, transparent)'
                    : 'var(--border)',
                }}
              >
                <div className="flex items-center justify-between gap-2">
                  <span
                    className={`text-sm ${isPrimary ? 'font-extrabold' : 'font-semibold'}`}
                  >
                    {cand.rank}. {cand.display_name}
                  </span>
                  <span
                    className="shrink-0 text-xs font-bold"
                    style={{
                      color: isPrimary ? 'var(--primary)' : 'var(--text-muted)',
                    }}
                  >
                    <CountUp value={pct} decimals={1} suffix="%" duration={0.6} /> ·{' '}
                    {cand.base_urgency}
                  </span>
                </div>

                {/* Probability progress bar */}
                <div
                  className="mt-2 h-2 w-full overflow-hidden rounded-full"
                  style={{ backgroundColor: 'var(--surface-container)' }}
                >
                  <div
                    className="prob-bar-fill h-full rounded-full"
                    style={{
                      width: `${pct}%`,
                      backgroundColor: isPrimary ? 'var(--primary)' : 'var(--secondary)',
                      transformOrigin: 'left center',
                    }}
                  />
                </div>

                {cand.reasoning_summary && (
                  <p
                    className="mt-2 text-xs"
                    style={{ color: 'var(--text-muted)' }}
                  >
                    {cand.reasoning_summary}
                  </p>
                )}

                {(cand.supporting_symptoms.length > 0 ||
                  cand.missing_hallmarks.length > 0) && (
                  <div className="mt-2 flex flex-wrap gap-1.5">
                    {cand.supporting_symptoms.slice(0, 4).map((s) => (
                      <span
                        key={s}
                        className="rounded-md border px-2 py-0.5 text-[11px] font-semibold"
                        style={{
                          backgroundColor: 'var(--ok-bg)',
                          borderColor: 'var(--ok-border)',
                          color: 'var(--ok)',
                        }}
                      >
                        ✓ {s}
                      </span>
                    ))}
                    {cand.missing_hallmarks.slice(0, 3).map((s) => {
                      const key = keyByDisplayName[s.toLowerCase()];
                      if (key) {
                        return (
                          <button
                            key={s}
                            type="button"
                            onClick={() => onAddFollowUpSymptom(key)}
                            title="Tap to add symptom"
                            className="rounded-md border px-2 py-0.5 text-[11px] font-semibold transition hover:border-[var(--primary)]"
                            style={{
                              backgroundColor: 'var(--surface-container)',
                              borderColor: 'var(--border)',
                              color: 'var(--text-muted)',
                            }}
                          >
                            + {s}
                          </button>
                        );
                      }
                      return (
                        <span
                          key={s}
                          className="rounded-md border px-2 py-0.5 text-[11px] font-semibold"
                          style={{
                            backgroundColor: 'var(--surface-container)',
                            borderColor: 'var(--border)',
                            color: 'var(--text-muted)',
                          }}
                        >
                          ? {s}
                        </span>
                      );
                    })}
                  </div>
                )}
              </div>
            );
          })}
        </div>
      </section>

      {/* 6. Collapsible Alternative Causes */}
      {(result.alternative_causes.length > 0 ||
        result.symptom_causes.length > 0) && (
        <section className="triage-card-reveal vital-card overflow-hidden">
          <button
            type="button"
            onClick={() => setShowOtherCauses((p) => !p)}
            className="flex w-full items-center justify-between px-4 py-3 text-left text-sm font-semibold transition hover:bg-[var(--surface-container)]"
          >
            <span>
              Other Possible Causes ({result.alternative_causes.length} conditions)
            </span>
            <ChevronDown
              className={`h-4 w-4 transition-transform duration-200 ${
                showOtherCauses ? 'rotate-180' : ''
              }`}
              style={{ color: 'var(--text-muted)' }}
            />
          </button>
          <Collapsible open={showOtherCauses}>
            <div
              className="space-y-3 border-t px-4 py-3.5 text-xs"
              style={{ borderColor: 'var(--border)' }}
            >
              {result.alternative_causes.length > 0 && (
                <div>
                  <p
                    className="mb-2 font-bold uppercase tracking-wide"
                    style={{ color: 'var(--text-muted)' }}
                  >
                    Alternative Diseases Sharing These Symptoms
                  </p>
                  <div className="space-y-2">
                    {result.alternative_causes.map((alt) => (
                      <div key={alt.disease}>
                        <p className="font-bold">
                          {alt.display_name} ({alt.base_urgency} urgency)
                        </p>
                        <p style={{ color: 'var(--text-muted)' }}>{alt.why_possible}</p>
                      </div>
                    ))}
                  </div>
                </div>
              )}
              {result.symptom_causes.length > 0 && (
                <div>
                  <p
                    className="mb-1.5 font-bold uppercase tracking-wide"
                    style={{ color: 'var(--text-muted)' }}
                  >
                    Possible Causes by Symptom
                  </p>
                  <div className="space-y-1">
                    {result.symptom_causes.map((grp) => (
                      <p key={grp.symptom}>
                        <strong>{grp.display_name}:</strong>{' '}
                        {grp.possible_diseases.join(', ')}
                      </p>
                    ))}
                  </div>
                </div>
              )}
            </div>
          </Collapsible>
        </section>
      )}

      {/* 7. Collapsible Rule Logic & Symptom Weights */}
      <section className="triage-card-reveal vital-card overflow-hidden">
        <button
          type="button"
          onClick={() => setShowRuleLogic((p) => !p)}
          className="flex w-full items-center justify-between px-4 py-3 text-left text-sm font-semibold transition hover:bg-[var(--surface-container)]"
        >
          <span>
            Rule Logic &amp; Symptom Weights ({result.inference_trace.length} rules
            fired)
          </span>
          <ChevronDown
            className={`h-4 w-4 transition-transform duration-200 ${
              showRuleLogic ? 'rotate-180' : ''
            }`}
            style={{ color: 'var(--text-muted)' }}
          />
        </button>
        <Collapsible open={showRuleLogic}>
          <div
            className="space-y-3 border-t px-4 py-3.5 text-xs"
            style={{ borderColor: 'var(--border)' }}
          >
            {result.symptom_contributions.length > 0 && (
              <div>
                <p
                  className="mb-2 font-bold uppercase tracking-wide"
                  style={{ color: 'var(--text-muted)' }}
                >
                  Key Symptom Drivers
                </p>
                <div className="flex flex-wrap gap-1.5">
                  {result.symptom_contributions.map((c) => (
                    <span
                      key={c.symptom}
                      className="rounded-lg border px-2 py-1 font-medium"
                      style={{
                        backgroundColor: 'var(--surface-low)',
                        borderColor: 'var(--border)',
                      }}
                    >
                      {c.display_name} (+{c.log_likelihood_lift.toFixed(2)})
                    </span>
                  ))}
                </div>
              </div>
            )}
            <div>
              <p
                className="mb-2 font-bold uppercase tracking-wide"
                style={{ color: 'var(--text-muted)' }}
              >
                Expert System Inference Chain
              </p>
              <div className="space-y-2">
                {result.inference_trace.map((step) => (
                  <p key={`${step.iteration}-${step.rule_name}`}>
                    <code
                      className="rounded px-1.5 py-0.5 font-mono text-[11px] font-bold"
                      style={{
                        backgroundColor: 'var(--surface-container)',
                        color: 'var(--primary)',
                      }}
                    >
                      Step {step.iteration} · {step.rule_name}
                    </code>{' '}
                    {step.explanation}
                  </p>
                ))}
              </div>
            </div>
          </div>
        </Collapsible>
      </section>

      <p
        className="px-2 pb-1 text-center text-xs"
        style={{ color: 'var(--text-muted)' }}
      >
        {result.disclaimer}
      </p>
    </div>
  );
}

function News2Card({ news2 }: { news2: News2Summary }) {
  const accent =
    news2.tier.toUpperCase() === 'CRITICAL'
      ? '#ef4444'
      : news2.tier.toUpperCase() === 'HIGH'
        ? '#f59e0b'
        : news2.tier.toUpperCase() === 'MODERATE'
          ? 'var(--secondary)'
          : '#10b981';

  return (
    <section
      className="vital-card p-3.5"
      style={{
        borderColor: `color-mix(in srgb, ${accent} 45%, transparent)`,
      }}
    >
      <div className="flex flex-wrap items-center gap-2.5">
        <span
          className="rounded-lg border px-2.5 py-1 text-xs font-extrabold"
          style={{
            color: accent,
            backgroundColor: `color-mix(in srgb, ${accent} 16%, transparent)`,
            borderColor: `color-mix(in srgb, ${accent} 45%, transparent)`,
          }}
        >
          NEWS2 SCORE: <CountUp value={news2.score} decimals={0} duration={0.55} />
        </span>
        <span className="text-sm font-bold">{news2.risk_level}</span>
      </div>
      {news2.alerts.length > 0 && (
        <div className="mt-2 flex flex-wrap gap-1.5">
          {news2.alerts.map((a) => (
            <span
              key={a}
              className="rounded-md px-2 py-0.5 text-[11px] font-semibold"
              style={{
                color: accent,
                backgroundColor: `color-mix(in srgb, ${accent} 12%, transparent)`,
              }}
            >
              {a}
            </span>
          ))}
        </div>
      )}
    </section>
  );
}

interface FollowUpQuestionsCardProps {
  title?: string;
  subtitle?: string;
  badgeLabel?: string;
  followUps: FollowUpSymptom[];
  absentSymptoms: string[];
  symptomDisplayByKey: Record<string, string>;
  needsNarrowing: boolean;
  isLoading?: boolean;
  onAddSymptom: (key: string) => void;
  onMarkAbsent: (key: string) => void;
  onRemoveAbsent: (key: string) => void;
  footerAction?: React.ReactNode;
}

function FollowUpQuestionsCard({
  title = 'Quick Follow-Up Questions',
  subtitle = 'Tap Yes or No to immediately refine your assessment.',
  badgeLabel,
  followUps,
  absentSymptoms,
  symptomDisplayByKey,
  needsNarrowing,
  isLoading = false,
  onAddSymptom,
  onMarkAbsent,
  onRemoveAbsent,
  footerAction,
}: FollowUpQuestionsCardProps) {
  const [showAll, setShowAll] = useState(false);
  const listRef = useRef<HTMLDivElement>(null);
  const defaultLimit = needsNarrowing ? 4 : 2;
  const visible = showAll ? followUps.slice(0, 5) : followUps.slice(0, defaultLimit);
  const hasMore = followUps.length > defaultLimit;
  const listKey = visible.map((f) => f.symptom).join(',');

  useGSAP(
    () => {
      if (!listRef.current || prefersReducedMotion()) return;
      const items = listRef.current.querySelectorAll('.followup-item');
      if (items.length === 0) return;
      gsap.fromTo(
        items,
        { opacity: 0, x: -10 },
        {
          opacity: 1,
          x: 0,
          duration: 0.28,
          stagger: 0.05,
          ease: 'power2.out',
          clearProps: 'transform',
        },
      );
    },
    { scope: listRef, dependencies: [listKey, showAll] },
  );

  return (
    <section
      className="vital-card p-3.5 sm:p-4"
      style={{
        borderColor: needsNarrowing
          ? 'color-mix(in srgb, var(--primary) 60%, transparent)'
          : 'var(--border)',
      }}
    >
      <div className="flex flex-wrap items-center justify-between gap-2">
        <div className="flex flex-wrap items-center gap-2">
          <HelpCircle className="h-4 w-4 shrink-0" style={{ color: 'var(--primary)' }} />
          <h3 className="text-sm font-extrabold">{title}</h3>
          <span
            className="rounded-full px-2 py-0.5 text-[11px] font-bold"
            style={{
              backgroundColor: needsNarrowing
                ? 'var(--primary-container)'
                : 'var(--surface-container)',
              color: needsNarrowing
                ? 'var(--primary-on-container)'
                : 'var(--text-muted)',
            }}
          >
            {badgeLabel ?? (needsNarrowing ? 'Helps narrow down' : 'Optional check')}
          </span>
        </div>

        {isLoading ? (
          <Loader2
            className="h-3.5 w-3.5 animate-spin"
            style={{ color: 'var(--primary)' }}
          />
        ) : (
          hasMore && (
            <button
              type="button"
              onClick={() => setShowAll((p) => !p)}
              className="text-xs font-semibold hover:underline"
              style={{ color: 'var(--primary)' }}
            >
              {showAll
                ? 'Show less'
                : `Show all (${Math.min(5, followUps.length)})`}
            </button>
          )
        )}
      </div>

      <p className="mt-1 text-xs" style={{ color: 'var(--text-muted)' }}>
        {subtitle}
      </p>

      {visible.length > 0 && (
        <div ref={listRef} className="mt-3 space-y-2">
          {visible.map((f) => (
            <div
              key={f.symptom}
              className="followup-item flex flex-col gap-2.5 rounded-xl border p-3 sm:flex-row sm:items-center sm:justify-between"
              style={{
                backgroundColor: 'var(--surface-low)',
                borderColor: 'var(--border)',
              }}
            >
              <div className="min-w-0">
                <p className="text-[13px] font-bold">
                  Do you also have {f.display_name.toLowerCase()}?
                </p>
                {f.symptom_description && (
                  <p
                    className="mt-0.5 text-xs"
                    style={{ color: 'var(--text-muted)' }}
                  >
                    {f.symptom_description}
                  </p>
                )}
              </div>
              <div className="flex shrink-0 gap-2">
                <button
                  type="button"
                  onClick={() => onAddSymptom(f.symptom)}
                  className="inline-flex flex-1 items-center justify-center gap-1 rounded-lg px-3 py-1.5 text-xs font-bold transition sm:flex-none"
                  style={{
                    backgroundColor: 'var(--primary-container)',
                    color: 'var(--primary-on-container)',
                  }}
                >
                  <Check className="h-3.5 w-3.5" />
                  Yes
                </button>
                <button
                  type="button"
                  onClick={() => onMarkAbsent(f.symptom)}
                  className="inline-flex flex-1 items-center justify-center gap-1 rounded-lg border px-3 py-1.5 text-xs font-semibold transition hover:bg-[var(--surface-container)] sm:flex-none"
                  style={{
                    borderColor: 'var(--border)',
                    color: 'var(--text-muted)',
                  }}
                >
                  <X className="h-3.5 w-3.5" />
                  No
                </button>
              </div>
            </div>
          ))}
        </div>
      )}

      {absentSymptoms.length > 0 && (
        <div className="mt-3 flex flex-wrap items-center gap-1.5">
          <span
            className="text-xs font-semibold"
            style={{ color: 'var(--text-muted)' }}
          >
            Ruled out:
          </span>
          {absentSymptoms.map((k) => (
            <button
              key={k}
              type="button"
              onClick={() => onRemoveAbsent(k)}
              className="inline-flex items-center gap-1 rounded-lg border px-2 py-0.5 text-[11px] font-medium transition hover:border-[var(--primary)]"
              style={{
                backgroundColor: 'var(--surface-container)',
                borderColor: 'var(--border)',
              }}
            >
              No {symptomDisplayByKey[k] ?? k}
              <X className="h-3 w-3 opacity-75" />
            </button>
          ))}
        </div>
      )}

      {footerAction && <div className="mt-3">{footerAction}</div>}
    </section>
  );
}
