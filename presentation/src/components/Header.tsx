import { BarChart3, History, Hospital, Moon, Settings, Sun } from 'lucide-react';

interface HeaderProps {
  connected: boolean;
  historyCount: number;
  isDark: boolean;
  onOpenHistory: () => void;
  onOpenMetrics: () => void;
  onToggleTheme: () => void;
  onOpenSettings: () => void;
}

export function Header({
  connected,
  historyCount,
  isDark,
  onOpenHistory,
  onOpenMetrics,
  onToggleTheme,
  onOpenSettings,
}: HeaderProps) {
  return (
    <header
      className="sticky top-0 z-30 border-b backdrop-blur-md"
      style={{
        backgroundColor: 'color-mix(in srgb, var(--header) 92%, transparent)',
        borderColor: 'var(--border)',
      }}
    >
      <div className="mx-auto flex h-14 max-w-[1280px] items-center justify-between gap-2 px-3 sm:h-16 sm:px-5">
        <div className="flex min-w-0 items-center gap-2.5">
          <div
            className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg text-white sm:h-9 sm:w-9"
            style={{
              background: 'linear-gradient(135deg, var(--primary), var(--secondary))',
            }}
          >
            <Hospital className="h-[18px] w-[18px] sm:h-5 sm:w-5" />
          </div>
          <div className="flex min-w-0 items-center gap-2.5">
            <h1 className="truncate text-[17px] font-extrabold tracking-tight sm:text-lg">
              <span className="sm:hidden">VitalAI</span>
              <span className="hidden sm:inline">VitalAI Clinical Triage</span>
            </h1>
            <span
              className="hidden items-center gap-1.5 rounded-full border px-2 py-0.5 text-[11px] font-semibold md:inline-flex"
              style={{
                borderColor: connected ? 'var(--ok-border)' : 'var(--danger-border)',
                backgroundColor: connected ? 'var(--ok-bg)' : 'var(--danger-bg)',
                color: connected ? 'var(--ok)' : 'var(--danger-text)',
              }}
            >
              <span
                className="h-1.5 w-1.5 rounded-full"
                style={{
                  backgroundColor: connected ? '#10b981' : '#ef4444',
                }}
              />
              {connected ? 'API Ready' : 'Offline'}
            </span>
          </div>
        </div>

        <nav className="flex shrink-0 items-center gap-1 sm:gap-1.5">
          <button
            type="button"
            onClick={onOpenMetrics}
            title="Model Evaluation Audit"
            className="inline-flex h-9 items-center gap-1.5 rounded-lg px-2 text-xs font-semibold transition hover:bg-[var(--surface-container)] sm:px-3"
            style={{ color: 'var(--text-muted)' }}
          >
            <BarChart3 className="h-[17px] w-[17px]" />
            <span className="hidden md:inline">Model Audit</span>
          </button>

          <button
            type="button"
            onClick={onOpenHistory}
            title={`Consultation History (${historyCount})`}
            className="relative inline-flex h-9 items-center gap-1.5 rounded-lg px-2 text-xs font-semibold transition hover:bg-[var(--surface-container)] sm:px-3"
            style={{ color: 'var(--text)' }}
          >
            <History className="h-[17px] w-[17px]" />
            <span className="hidden sm:inline">History ({historyCount})</span>
            {historyCount > 0 && (
              <span
                className="absolute -top-0.5 right-0.5 flex h-4 min-w-4 items-center justify-center rounded-full px-1 text-[10px] font-bold text-white sm:hidden"
                style={{ backgroundColor: 'var(--primary)' }}
              >
                {historyCount}
              </span>
            )}
          </button>

          <button
            type="button"
            onClick={onToggleTheme}
            title={isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode'}
            aria-label={isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode'}
            className="inline-flex h-9 w-9 items-center justify-center rounded-lg transition hover:bg-[var(--surface-container)]"
            style={{ color: 'var(--text-muted)' }}
          >
            {isDark ? <Sun className="h-[18px] w-[18px]" /> : <Moon className="h-[18px] w-[18px]" />}
          </button>

          <button
            type="button"
            onClick={onOpenSettings}
            title="API & AI Translator Settings"
            aria-label="API & AI Translator Settings"
            className="inline-flex h-9 w-9 items-center justify-center rounded-lg transition hover:bg-[var(--surface-container)]"
            style={{ color: 'var(--text-muted)' }}
          >
            <Settings className="h-[18px] w-[18px]" />
          </button>
        </nav>
      </div>
    </header>
  );
}
