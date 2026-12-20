import { useGSAP } from '@gsap/react';
import gsap from 'gsap';
import {
  FolderOpen,
  History,
  Loader2,
  RefreshCw,
  RotateCcw,
  Trash2,
  X,
} from 'lucide-react';
import { useRef } from 'react';

import { hasAnyVitals, type SavedConsultationRecord } from '../types/triage';
import { prefersReducedMotion } from './MotionPrimitives';

interface HistoryDrawerProps {
  open: boolean;
  records: SavedConsultationRecord[];
  isLoading: boolean;
  onClose: () => void;
  onRefresh: () => void;
  onRestore: (record: SavedConsultationRecord) => void;
  onDelete: (id: string) => void;
}

function urgencyColor(urgency: string): string {
  switch (urgency.toLowerCase()) {
    case 'critical':
      return '#ef4444';
    case 'high':
      return '#f59e0b';
    case 'moderate':
      return 'var(--secondary)';
    default:
      return '#10b981';
  }
}

export function HistoryDrawer({
  open,
  records,
  isLoading,
  onClose,
  onRefresh,
  onRestore,
  onDelete,
}: HistoryDrawerProps) {
  const rootRef = useRef<HTMLDivElement>(null);
  const backdropRef = useRef<HTMLDivElement>(null);
  const panelRef = useRef<HTMLElement>(null);

  useGSAP(
    () => {
      if (!open || !backdropRef.current || !panelRef.current) return;
      if (prefersReducedMotion()) {
        gsap.set(backdropRef.current, { opacity: 1 });
        gsap.set(panelRef.current, { x: 0 });
        return;
      }
      gsap.fromTo(
        backdropRef.current,
        { opacity: 0 },
        { opacity: 1, duration: 0.24, ease: 'power2.out' },
      );
      gsap.fromTo(
        panelRef.current,
        { x: '100%' },
        { x: '0%', duration: 0.32, ease: 'power3.out', clearProps: 'transform' },
      );
      const cards = panelRef.current.querySelectorAll('.history-card');
      if (cards.length > 0) {
        gsap.fromTo(
          cards,
          { opacity: 0, y: 12 },
          {
            opacity: 1,
            y: 0,
            duration: 0.28,
            stagger: 0.04,
            delay: 0.1,
            ease: 'power2.out',
            clearProps: 'transform',
          },
        );
      }
    },
    { scope: rootRef, dependencies: [open, records.length] },
  );

  if (!open) return null;

  return (
    <div ref={rootRef} className="fixed inset-0 z-50 flex justify-end">
      <div
        ref={backdropRef}
        className="absolute inset-0 bg-black/50 backdrop-blur-[2px]"
        onClick={onClose}
      />
      <aside
        ref={panelRef}
        className="relative z-10 flex h-full w-full max-w-[390px] flex-col border-l shadow-2xl"
        style={{
          backgroundColor: 'var(--header)',
          borderColor: 'var(--border)',
        }}
      >
        <div
          className="flex items-center justify-between gap-2 border-b px-4 py-3.5"
          style={{ borderColor: 'var(--border)' }}
        >
          <div className="flex items-center gap-2">
            <History className="h-5 w-5" style={{ color: 'var(--primary)' }} />
            <h2 className="text-base font-bold">
              Consultation History ({records.length})
            </h2>
          </div>
          <div className="flex items-center gap-1">
            <button
              type="button"
              onClick={onRefresh}
              title="Refresh history"
              className="inline-flex h-8 w-8 items-center justify-center rounded-lg hover:bg-[var(--surface-container)]"
              style={{ color: 'var(--text-muted)' }}
            >
              <RefreshCw className="h-4 w-4" />
            </button>
            <button
              type="button"
              onClick={onClose}
              title="Close"
              className="inline-flex h-8 w-8 items-center justify-center rounded-lg hover:bg-[var(--surface-container)]"
              style={{ color: 'var(--text-muted)' }}
            >
              <X className="h-4 w-4" />
            </button>
          </div>
        </div>

        <div className="flex-1 overflow-y-auto p-3.5">
          {isLoading ? (
            <div className="flex h-48 items-center justify-center">
              <Loader2
                className="h-6 w-6 animate-spin"
                style={{ color: 'var(--primary)' }}
              />
            </div>
          ) : records.length === 0 ? (
            <div className="flex h-64 flex-col items-center justify-center px-6 text-center">
              <FolderOpen
                className="mb-2.5 h-10 w-10"
                style={{ color: 'var(--text-muted)' }}
              />
              <p className="text-sm font-bold">No saved consultations yet</p>
              <p
                className="mt-1 text-xs"
                style={{ color: 'var(--text-muted)' }}
              >
                Run a triage assessment and tap Save History to archive patient cases
                locally.
              </p>
            </div>
          ) : (
            <div className="space-y-2.5">
              {records.map((rec, idx) => {
                const uColor = urgencyColor(rec.urgency);
                const ageSex =
                  rec.demographics?.age != null
                    ? ` · ${rec.demographics.age}y ${rec.demographics.sex}`
                    : '';
                const key = rec.id ?? `${rec.patient_name}-${idx}`;
                return (
                  <div
                    key={key}
                    className="history-card rounded-xl border p-3"
                    style={{
                      backgroundColor: 'var(--surface-low)',
                      borderColor: 'var(--border)',
                    }}
                  >
                    <div className="flex items-start justify-between gap-2">
                      <p className="truncate text-sm font-bold">
                        {rec.patient_name}
                        {ageSex}
                      </p>
                      <span
                        className="shrink-0 rounded-full border px-2 py-0.5 text-[10px] font-extrabold"
                        style={{
                          color: uColor,
                          backgroundColor: `color-mix(in srgb, ${uColor} 15%, transparent)`,
                          borderColor: `color-mix(in srgb, ${uColor} 45%, transparent)`,
                        }}
                      >
                        {rec.urgency.toUpperCase()}
                      </span>
                    </div>

                    <p
                      className="mt-1 text-xs font-semibold"
                      style={{ color: 'var(--primary)' }}
                    >
                      {rec.primary_disease} · {rec.symptoms.length} symptom(s)
                      {hasAnyVitals(rec.vitals)
                        ? ` · BP ${rec.vitals?.bp_sys ?? '--'}/${rec.vitals?.bp_dia ?? '--'}`
                        : ''}
                    </p>
                    <p
                      className="mt-0.5 text-[11px]"
                      style={{ color: 'var(--text-muted)' }}
                    >
                      {rec.timestamp} · {rec.specialist}
                    </p>

                    <div className="mt-2.5 flex items-center gap-2">
                      <button
                        type="button"
                        onClick={() => {
                          onClose();
                          onRestore(rec);
                        }}
                        className="inline-flex items-center gap-1 rounded-lg px-3 py-1 text-xs font-bold transition"
                        style={{
                          backgroundColor: 'var(--primary-container)',
                          color: 'var(--primary-on-container)',
                        }}
                      >
                        <RotateCcw className="h-3.5 w-3.5" />
                        Load
                      </button>
                      {rec.id && (
                        <button
                          type="button"
                          onClick={() => onDelete(rec.id!)}
                          className="inline-flex items-center gap-1 rounded-lg border px-2.5 py-1 text-xs font-semibold transition hover:bg-[var(--danger-bg)]"
                          style={{
                            borderColor: 'var(--border)',
                            color: 'var(--danger-text)',
                          }}
                        >
                          <Trash2 className="h-3.5 w-3.5" />
                          Delete
                        </button>
                      )}
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </div>
      </aside>
    </div>
  );
}
