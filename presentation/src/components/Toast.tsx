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
  if (!toast) return null;

  return (
    <div className="pointer-events-none fixed inset-x-0 bottom-20 z-50 flex justify-center px-4 sm:bottom-5">
      <div
        role="status"
        className="animate-fade-up pointer-events-auto flex items-center gap-3 rounded-xl border px-4 py-2.5 text-sm shadow-xl"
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
