import { useGSAP } from '@gsap/react';
import gsap from 'gsap';
import { BarChart3, Loader2, X } from 'lucide-react';
import { useEffect, useRef, useState } from 'react';

import type { VitalApiClient } from '../services/api';
import type { CompactMetricsResponse, ModelMetricEntry } from '../types/triage';
import { ModalShell, prefersReducedMotion } from './MotionPrimitives';

interface MetricsModalProps {
  open: boolean;
  apiClient: VitalApiClient;
  onClose: () => void;
}

function fmtPct(value: unknown): string {
  if (typeof value !== 'number' || !Number.isFinite(value)) return '—';
  return `${(value * 100).toFixed(2)}%`;
}

function fmtNum(value: unknown, digits = 4): string {
  if (typeof value !== 'number' || !Number.isFinite(value)) return '—';
  return value.toFixed(digits);
}

function getModelLabel(rec: ModelMetricEntry): string {
  return rec.model_name ?? rec.name ?? 'Model';
}

export function MetricsModal({ open, apiClient, onClose }: MetricsModalProps) {
  const [data, setData] = useState<CompactMetricsResponse | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);
  const bodyRef = useRef<HTMLDivElement>(null);

  useGSAP(
    () => {
      if (!data || !bodyRef.current || prefersReducedMotion()) return;
      const stats = bodyRef.current.querySelectorAll('.metric-stat');
      const rows = bodyRef.current.querySelectorAll('.metric-row');
      if (stats.length > 0) {
        gsap.fromTo(
          stats,
          { opacity: 0, y: 10, scale: 0.96 },
          { opacity: 1, y: 0, scale: 1, duration: 0.3, stagger: 0.05, ease: 'power2.out' },
        );
      }
      if (rows.length > 0) {
        gsap.fromTo(
          rows,
          { opacity: 0, x: -8 },
          { opacity: 1, x: 0, duration: 0.28, stagger: 0.06, delay: 0.12, ease: 'power2.out' },
        );
      }
    },
    { scope: bodyRef, dependencies: [data] },
  );

  useEffect(() => {
    if (!open) return;
    let active = true;
    setLoading(true);
    setError(null);
    apiClient
      .fetchMetrics()
      .then((res) => {
        if (!active) return;
        setData(res);
        setLoading(false);
      })
      .catch((err) => {
        if (!active) return;
        setError(err instanceof Error ? err.message : 'Unable to load metrics.');
        setLoading(false);
      });
    return () => {
      active = false;
    };
  }, [open, apiClient]);

  const diag = data?.dataset_diagnostics ?? {};

  return (
    <ModalShell
      open={open}
      onClose={onClose}
      maxWidthClass="max-w-3xl"
      className="flex max-h-[85vh] flex-col overflow-hidden"
    >
        <div
          className="flex items-center justify-between border-b px-5 py-3.5"
          style={{ borderColor: 'var(--border)' }}
        >
          <div className="flex items-center gap-2">
            <BarChart3 className="h-5 w-5" style={{ color: 'var(--primary)' }} />
            <h2 className="text-base font-bold">Model Evaluation &amp; Overfitting Audit</h2>
          </div>
          <button
            type="button"
            onClick={onClose}
            aria-label="Close"
            className="rounded-lg p-1 hover:bg-[var(--surface-container)]"
            style={{ color: 'var(--text-muted)' }}
          >
            <X className="h-4 w-4" />
          </button>
        </div>

        <div ref={bodyRef} className="overflow-y-auto p-5">
          {loading ? (
            <div className="flex h-40 items-center justify-center">
              <Loader2
                className="h-6 w-6 animate-spin"
                style={{ color: 'var(--primary)' }}
              />
            </div>
          ) : error ? (
            <div
              className="rounded-xl border p-4 text-sm font-medium"
              style={{
                backgroundColor: 'var(--danger-bg)',
                borderColor: 'var(--danger-border)',
                color: 'var(--danger-text)',
              }}
            >
              {error}
            </div>
          ) : data ? (
            <div className="space-y-4">
              {/* Dataset diagnostics grid */}
              <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-4">
                <StatCard label="Training Rows" value={String(diag.n_train ?? '—')} />
                <StatCard
                  label="Unique Patterns"
                  value={String(diag.n_unique_train_patterns ?? '—')}
                />
                <StatCard label="Features" value={String(diag.n_features ?? '—')} />
                <StatCard label="Diseases" value={String(diag.n_classes ?? '—')} />
              </div>

              {data.recommended_model && (
                <div
                  className="rounded-xl border px-3.5 py-2.5 text-xs font-semibold"
                  style={{
                    backgroundColor: 'var(--primary-container)',
                    borderColor: 'var(--primary)',
                    color: 'var(--primary-on-container)',
                  }}
                >
                  Recommended Model: {String(data.recommended_model.model_type ?? '—')}{' '}
                  (alpha = {String(data.recommended_model.alpha ?? '—')}) • Audit Gate:{' '}
                  {String(data.recommended_model.overfitting_audit?.status ?? '—')}
                </div>
              )}

              {/* 3-model comparison table */}
              <div className="overflow-x-auto rounded-xl border" style={{ borderColor: 'var(--border)' }}>
                <table className="w-full min-w-[540px] border-collapse text-left text-xs">
                  <thead>
                    <tr
                      className="border-b"
                      style={{
                        backgroundColor: 'var(--surface-container)',
                        borderColor: 'var(--border)',
                        color: 'var(--text-muted)',
                      }}
                    >
                      <th className="px-3 py-2.5 font-bold">Model</th>
                      <th className="px-3 py-2.5 font-bold">Train Acc</th>
                      <th className="px-3 py-2.5 font-bold">Test Acc</th>
                      <th className="px-3 py-2.5 font-bold">5-Fold CV</th>
                      <th className="px-3 py-2.5 font-bold">Gen. Gap</th>
                      <th className="px-3 py-2.5 font-bold">20% Drop Err</th>
                    </tr>
                  </thead>
                  <tbody>
                    {data.model_comparison.map((rec) => {
                      const audit = rec.overfitting_audit;
                      const trainAcc =
                        audit?.train_accuracy ??
                        rec.train_metrics?.accuracy ??
                        rec.train_accuracy;
                      const testAcc = rec.test_metrics?.accuracy;
                      const cvAcc =
                        rec.cv_summary?.mean_accuracy ??
                        (audit?.cv_error_rate != null
                          ? 1 - audit.cv_error_rate
                          : undefined);
                      const gap =
                        audit?.cv_generalization_gap ??
                        rec.cv_summary?.generalization_gap;
                      return (
                        <tr
                          key={getModelLabel(rec)}
                          className="metric-row border-b last:border-b-0"
                          style={{ borderColor: 'var(--border)' }}
                        >
                          <td className="px-3 py-2.5 font-bold">{getModelLabel(rec)}</td>
                          <td className="px-3 py-2.5">{fmtPct(trainAcc)}</td>
                          <td className="px-3 py-2.5">{fmtPct(testAcc)}</td>
                          <td className="px-3 py-2.5">{fmtPct(cvAcc)}</td>
                          <td className="px-3 py-2.5">{fmtNum(gap)}</td>
                          <td className="px-3 py-2.5">
                            {fmtPct(audit?.dropout_20_error_rate)}
                          </td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </div>
            </div>
          ) : null}
        </div>
    </ModalShell>
  );
}

function StatCard({ label, value }: { label: string; value: string }) {
  return (
    <div
      className="metric-stat rounded-xl border p-3"
      style={{
        backgroundColor: 'var(--surface-low)',
        borderColor: 'var(--border)',
      }}
    >
      <p className="text-[11px] font-semibold" style={{ color: 'var(--text-muted)' }}>
        {label}
      </p>
      <p className="mt-1 text-lg font-extrabold">{value}</p>
    </div>
  );
}
