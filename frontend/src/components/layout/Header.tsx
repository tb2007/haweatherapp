import { useState, useEffect } from 'react';
import { SiteShareButton } from '../ui/SiteShareButton';

export function Header({ lastUpdated, pollIntervalMs }: { lastUpdated: Date | null; pollIntervalMs: number }) {
  const [secondsLeft, setSecondsLeft] = useState<number | null>(null);

  useEffect(() => {
    if (!lastUpdated) return;
    const tick = () => {
      const elapsed = (Date.now() - lastUpdated.getTime()) / 1000;
      setSecondsLeft(Math.max(0, Math.round(pollIntervalMs / 1000 - elapsed)));
    };
    tick();
    const id = setInterval(tick, 1000);
    return () => clearInterval(id);
  }, [lastUpdated, pollIntervalMs]);

  return (
    <header className="sticky top-0 z-50 flex items-center justify-between gap-3 border-b border-slate-600/60 bg-slate-800/90 px-4 py-3 backdrop-blur">
      <div className="flex min-w-0 items-center gap-3">
        <span className="text-xl">🌤</span>
        <h1 className="truncate text-base font-semibold tracking-wide text-slate-100">Green Mountain Weather</h1>
      </div>
      <div className="flex shrink-0 items-center gap-3">
        <div className="flex items-center gap-2">
        <span className="relative flex h-2.5 w-2.5">
          <span className="absolute inline-flex h-full w-full animate-ping rounded-full bg-green-400 opacity-75" />
          <span className="relative inline-flex h-2.5 w-2.5 rounded-full bg-green-500" />
        </span>
        <span className="whitespace-nowrap text-xs text-slate-400">
          {secondsLeft !== null ? (
            <>
              <span className="hidden sm:inline">Next update in </span>
              {secondsLeft}s
            </>
          ) : (
            <span className="hidden sm:inline">Connecting...</span>
          )}
        </span>
        </div>
        <SiteShareButton compact />
      </div>
    </header>
  );
}
