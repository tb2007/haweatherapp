import { useState } from 'react';

/**
 * Header share button: always shares the site's home page (not the current
 * view), via the native share sheet, falling back to copying the link.
 * View-specific sharing lives in WebcamPanel's own Share button.
 */
export function SiteShareButton({ compact = false, className = '' }: { compact?: boolean; className?: string }) {
  const [copied, setCopied] = useState(false);

  const share = async () => {
    const url = `${window.location.origin}/`;
    try {
      if (navigator.share) await navigator.share({ title: document.title, url });
      else {
        await navigator.clipboard.writeText(url);
        setCopied(true);
        setTimeout(() => setCopied(false), 2000);
      }
    } catch {
      /* user cancelled the share sheet */
    }
  };

  return (
    <button
      onClick={share}
      title="Share Green Mountain Weather"
      aria-label="Share Green Mountain Weather"
      className={`whitespace-nowrap rounded-lg bg-slate-600 font-medium text-slate-300 transition-colors hover:bg-slate-500 ${
        compact ? 'px-2.5 py-1 text-xs' : 'px-3 py-1.5 text-sm'
      } ${className}`}
    >
      {copied ? '✓' : '🔗'}
      <span className={compact ? 'ml-1 hidden sm:inline' : 'ml-1'}>{copied ? 'Link copied' : 'Share'}</span>
    </button>
  );
}
