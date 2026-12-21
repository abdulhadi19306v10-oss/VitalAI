import { Download, ExternalLink, Monitor, Smartphone, TabletSmartphone, X } from 'lucide-react';

import { ModalShell } from './MotionPrimitives';

const RELEASES_BASE = 'https://github.com/abdulhadi19306v10-oss/VitalAI/releases/latest';
const WINDOWS_EXE_URL = `${RELEASES_BASE}/download/VitalAI-Windows.exe`;
const ANDROID_APK_URL = `${RELEASES_BASE}/download/VitalAI-Android.apk`;
const IOS_IPA_URL = `${RELEASES_BASE}/download/VitalAI-iOS.ipa`;

interface DownloadModalProps {
  open: boolean;
  onClose: () => void;
}

export function DownloadModal({ open, onClose }: DownloadModalProps) {
  return (
    <ModalShell
      open={open}
      onClose={onClose}
      maxWidthClass="max-w-lg"
      className="max-h-[90vh] overflow-y-auto p-5"
    >
      <div className="mb-4 flex items-start justify-between gap-3">
        <div>
          <h2 className="text-base font-bold">Download VitalAI App</h2>
          <p className="mt-0.5 text-xs" style={{ color: 'var(--text-muted)' }}>
            Install the native desktop or mobile app. Both connect directly to the live cloud
            triage API.
          </p>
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

      <div className="space-y-3">
        {/* Windows Desktop card */}
        <div
          className="vital-press flex flex-col gap-3 rounded-xl border p-4 sm:flex-row sm:items-center sm:justify-between"
          style={{
            backgroundColor: 'var(--surface-low)',
            borderColor: 'var(--border)',
          }}
        >
          <div className="flex min-w-0 items-start gap-3">
            <div
              className="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg"
              style={{
                backgroundColor: 'var(--secondary-container)',
                color: 'var(--secondary-on-container)',
              }}
            >
              <Monitor className="h-5 w-5" />
            </div>
            <div className="min-w-0">
              <div className="text-sm font-bold">Windows Desktop (.exe)</div>
              <div className="text-xs" style={{ color: 'var(--text-muted)' }}>
                VitalAI-Windows.exe &middot; 8.3 MB &middot; Windows 10/11 (Tauri v2)
              </div>
              <div className="mt-0.5 text-[11px]" style={{ color: 'var(--text-muted)' }}>
                Connects directly to live cloud API
              </div>
            </div>
          </div>

          <a
            href={WINDOWS_EXE_URL}
            target="_blank"
            rel="noopener noreferrer"
            className="vital-press inline-flex h-9 shrink-0 items-center justify-center gap-1.5 rounded-lg px-3.5 text-xs font-bold text-white hover:opacity-95"
            style={{ backgroundColor: 'var(--primary)' }}
          >
            <Download className="h-3.5 w-3.5" />
            Download .exe
          </a>
        </div>

        {/* Android Mobile card */}
        <div
          className="vital-press flex flex-col gap-3 rounded-xl border p-4 sm:flex-row sm:items-center sm:justify-between"
          style={{
            backgroundColor: 'var(--surface-low)',
            borderColor: 'var(--border)',
          }}
        >
          <div className="flex min-w-0 items-start gap-3">
            <div
              className="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg"
              style={{
                backgroundColor: 'var(--primary-container)',
                color: 'var(--primary-on-container)',
              }}
            >
              <Smartphone className="h-5 w-5" />
            </div>
            <div className="min-w-0">
              <div className="text-sm font-bold">Android Mobile (.apk)</div>
              <div className="text-xs" style={{ color: 'var(--text-muted)' }}>
                VitalAI-Android.apk &middot; 4.8 MB &middot; Android 8+ (Capacitor)
              </div>
              <div className="mt-0.5 text-[11px]" style={{ color: 'var(--text-muted)' }}>
                Allow &apos;Install unknown apps&apos; if prompted
              </div>
            </div>
          </div>

          <a
            href={ANDROID_APK_URL}
            target="_blank"
            rel="noopener noreferrer"
            className="vital-press inline-flex h-9 shrink-0 items-center justify-center gap-1.5 rounded-lg px-3.5 text-xs font-bold text-white hover:opacity-95"
            style={{ backgroundColor: 'var(--primary)' }}
          >
            <Download className="h-3.5 w-3.5" />
            Download .apk
          </a>
        </div>

        {/* iOS (iPhone & iPad) card */}
        <div
          className="vital-press flex flex-col gap-3 rounded-xl border p-4 sm:flex-row sm:items-center sm:justify-between"
          style={{
            backgroundColor: 'var(--surface-low)',
            borderColor: 'var(--border)',
          }}
        >
          <div className="flex min-w-0 items-start gap-3">
            <div
              className="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg"
              style={{
                backgroundColor: 'var(--secondary-container)',
                color: 'var(--secondary-on-container)',
              }}
            >
              <TabletSmartphone className="h-5 w-5" />
            </div>
            <div className="min-w-0">
              <div className="text-sm font-bold">iOS (iPhone &amp; iPad)</div>
              <div className="text-xs" style={{ color: 'var(--text-muted)' }}>
                Fastest: Open this site in Safari &rarr; Share &rarr; Add to Home Screen (no Mac
                required).
              </div>
              <div className="mt-0.5 text-[11px]" style={{ color: 'var(--text-muted)' }}>
                VitalAI-iOS.ipa (Unsigned) &middot; Sideload via AltStore / Sideloadly or build in
                Xcode
              </div>
            </div>
          </div>

          <a
            href={IOS_IPA_URL}
            target="_blank"
            rel="noopener noreferrer"
            className="vital-press inline-flex h-9 shrink-0 items-center justify-center gap-1.5 rounded-lg px-3.5 text-xs font-bold text-white hover:opacity-95"
            style={{ backgroundColor: 'var(--primary)' }}
          >
            <Download className="h-3.5 w-3.5" />
            Download .ipa
          </a>
        </div>
      </div>

      <div
        className="mt-4 flex flex-wrap items-center justify-between gap-2 border-t pt-3.5"
        style={{ borderColor: 'var(--border)' }}
      >
        <a
          href={RELEASES_BASE}
          target="_blank"
          rel="noopener noreferrer"
          className="inline-flex items-center gap-1 text-xs font-semibold hover:underline"
          style={{ color: 'var(--primary)' }}
        >
          View all releases on GitHub
          <ExternalLink className="h-3 w-3" />
        </a>

        <button
          type="button"
          onClick={onClose}
          className="vital-press rounded-lg border px-3.5 py-1.5 text-xs font-semibold hover:bg-[var(--surface-container)]"
          style={{ borderColor: 'var(--border)', color: 'var(--text)' }}
        >
          Close
        </button>
      </div>
    </ModalShell>
  );
}
