import { useCallback, useState } from 'react';

/**
 * Keeps a piece of UI state in a URL query parameter so views are shareable
 * (e.g. /?cam=snowcam&view=timelapse&tl=24). Uses history.replaceState, so it
 * doesn't add back-button entries. The default value is omitted from the URL.
 */
export function useUrlState<T extends string | number>(
  key: string,
  defaultValue: T,
  allowed?: readonly T[],
): [T, (value: T) => void] {
  const parse = (): T => {
    const raw = new URLSearchParams(window.location.search).get(key);
    if (raw == null) return defaultValue;
    const value = (typeof defaultValue === 'number' ? Number(raw) : raw) as T;
    if (allowed && !allowed.includes(value)) return defaultValue;
    return value;
  };

  const [value, setValue] = useState<T>(parse);

  const update = useCallback(
    (next: T) => {
      setValue(next);
      const params = new URLSearchParams(window.location.search);
      if (next === defaultValue) params.delete(key);
      else params.set(key, String(next));
      const qs = params.toString();
      window.history.replaceState(null, '', `${window.location.pathname}${qs ? `?${qs}` : ''}${window.location.hash}`);
    },
    [key, defaultValue],
  );

  return [value, update];
}
