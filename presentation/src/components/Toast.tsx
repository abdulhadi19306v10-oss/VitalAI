import { useGSAP } from '@gsap/react';
import gsap from 'gsap';
import { useRef } from 'react';

import { prefersReducedMotion } from './MotionPrimitives';

export interface ToastState {
  message: string;
  actionLabel?: string;
  onAction?: () => void;
}

interface ToastProps {
  toast: ToastState | null;
  onDismiss: () => void;
}

export function Toast({ toast, onDismiss }: ToastProps) {
  const pillRef = useRef<HTMLDivElement>(null);

  useGSAP(
    () => {
      if (!toast || !pillRef.current || prefersReducedMotion()) return;
      gsap.fromTo(
        pillRef.current,
        { opacity: 0, y: 20, scale: 0.94 },
        { opacity: 1, y: 0, scale: 1, duration: 0.28, ease: 'back.out(1.6)', clearProps: 'transform' },
      );
    },
    { dependencies: [toast?.message] },
  );

  if (!toast) return null;

  return (
    <div className="pointer-events-none fixed inset-x-0 bottom-20 z-50 flex justify-center px-4 sm:bottom-5">
      <div
        ref={pillRef}
        role="status"
        className="pointer-events-auto flex items-center gap-3 rounded-xl border px-4 py-2.5 text-sm shadow-xl"
        style={{
          backgroundColor: '#0f172a',
          borderColor: 'var(--border)',
          color: '#f8fafc',
        }}
      >
        <span>{toast.message}</span>
        {toast.actionLabel && toast.onAction && (
          <button
            type="button"
            onClick={() => {
              toast.onAction?.();
              onDismiss();
            }}
            className="font-bold transition hover:underline"
            style={{ color: '#2dd4bf' }}
          >
            {toast.actionLabel}
          </button>
        )}
      </div>
    </div>
  );
}
