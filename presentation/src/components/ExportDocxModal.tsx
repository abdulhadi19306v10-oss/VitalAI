import { Download, X } from 'lucide-react';
import { useEffect, useState } from 'react';

import { ModalShell } from './MotionPrimitives';

interface ExportDocxModalProps {
  open: boolean;
  initialName: string;
  onClose: () => void;
  onConfirm: (patientName: string) => void;
}

export function ExportDocxModal({
  open,
  initialName,
  onClose,
  onConfirm,
}: ExportDocxModalProps) {
  const [name, setName] = useState(initialName);

  useEffect(() => {
    if (open) setName(initialName);
  }, [open, initialName]);

  const submit = (e: React.FormEvent) => {
    e.preventDefault();
    onConfirm(name.trim());
    onClose();
  };

  return (
    <ModalShell open={open} onClose={onClose} maxWidthClass="max-w-md" className="p-5">
      <form onSubmit={submit}>
        <div className="mb-3 flex items-center justify-between">
          <h2 className="text-base font-bold">Download Consultation Sheet (.docx)</h2>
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

        <label className="block space-y-1">
          <span
            className="text-xs font-semibold"
            style={{ color: 'var(--text-muted)' }}
          >
            Patient Name / ID (optional)
          </span>
          <input
            type="text"
            autoFocus
            value={name}
            onChange={(e) => setName(e.target.value)}
            placeholder="Leave blank for handwritten fill-in"
            className="vital-input w-full px-3 py-2 text-sm"
          />
        </label>

        <div className="mt-5 flex justify-end gap-2">
          <button
            type="button"
            onClick={onClose}
            className="rounded-lg border px-4 py-2 text-xs font-semibold hover:bg-[var(--surface-container)]"
            style={{ borderColor: 'var(--border)' }}
          >
            Cancel
          </button>
          <button
            type="submit"
            className="inline-flex items-center gap-1.5 rounded-lg px-4 py-2 text-xs font-bold text-white hover:opacity-95"
            style={{ backgroundColor: 'var(--primary)' }}
          >
            <Download className="h-3.5 w-3.5" />
            Download .docx
          </button>
        </div>
      </form>
    </ModalShell>
  );
}
