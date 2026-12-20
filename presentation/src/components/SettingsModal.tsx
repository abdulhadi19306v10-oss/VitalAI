import { useEffect, useState } from 'react';
import { X } from 'lucide-react';

interface SettingsModalProps {
  open: boolean;
  initialUrl: string;
  initialApiKey: string;
  onClose: () => void;
  onSave: (url: string, apiKey: string) => void;
}

export function SettingsModal({
  open,
  initialUrl,
  initialApiKey,
  onClose,
  onSave,
}: SettingsModalProps) {
  const [url, setUrl] = useState(initialUrl);
  const [apiKey, setApiKey] = useState(initialApiKey);

  useEffect(() => {
    if (open) {
      setUrl(initialUrl);
      setApiKey(initialApiKey);
    }
  }, [open, initialUrl, initialApiKey]);

  if (!open) return null;

  const submit = (e: React.FormEvent) => {
    e.preventDefault();
    onSave(url.trim(), apiKey.trim());
    onClose();
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
      <div
        className="absolute inset-0 bg-black/55 backdrop-blur-[1px]"
        onClick={onClose}
      />
      <form
        onSubmit={submit}
        className="vital-card animate-fade-up relative z-10 w-full max-w-md p-5 shadow-2xl"
      >
        <div className="mb-4 flex items-center justify-between">
          <h2 className="text-base font-bold">API &amp; AI Translator Settings</h2>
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

        <div className="space-y-3.5">
          <label className="block space-y-1">
            <span
              className="text-xs font-semibold"
              style={{ color: 'var(--text-muted)' }}
            >
              Backend API URL
            </span>
            <input
              type="url"
              value={url}
              onChange={(e) => setUrl(e.target.value)}
              placeholder="http://127.0.0.1:8000"
              className="vital-input w-full px-3 py-2 text-sm"
            />
            <span
              className="block text-[11px]"
              style={{ color: 'var(--text-muted)' }}
            >
              On a phone over Wi-Fi, use your PC&apos;s LAN IP (e.g.
              http://192.168.1.5:8000).
            </span>
          </label>

          <label className="block space-y-1">
            <span
              className="text-xs font-semibold"
              style={{ color: 'var(--text-muted)' }}
            >
              AI Translator Key (optional, session-only)
            </span>
            <input
              type="password"
              value={apiKey}
              onChange={(e) => setApiKey(e.target.value)}
              placeholder="Gemini (AIza...), Groq (gsk_...), or OpenAI (sk-...)"
              className="vital-input w-full px-3 py-2 text-sm"
            />
            <span
              className="block text-[11px]"
              style={{ color: 'var(--text-muted)' }}
            >
              Leave blank to use backend .env or the offline local symptom parser.
            </span>
          </label>
        </div>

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
            className="rounded-lg px-4 py-2 text-xs font-bold text-white hover:opacity-95"
            style={{ backgroundColor: 'var(--primary)' }}
          >
            Save
          </button>
        </div>
      </form>
    </div>
  );
}
