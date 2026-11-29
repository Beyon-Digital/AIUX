import type { ElementEvent } from "@beyond-digital/aiux-protocol-types/elements";

export type { ElementEvent };

/** Props shared by every data view: `(data, onEvent)`. */
export type ElementViewProps<T> = {
  data: T;
  onEvent?: ((e: ElementEvent) => void) | undefined;
  className?: string | undefined;
};

/** Send one interaction out of an element as `{ action, payload }`. */
export function emit(
  onEvent: ((e: ElementEvent) => void) | undefined,
  action: string,
  payload: Record<string, unknown> = {},
): void {
  onEvent?.({ action, payload });
}

/** "48s" or "1m 5s", rounded to whole seconds. */
export function formatDuration(ms: number): string {
  const total = Math.max(0, Math.round(ms / 1000));
  const minutes = Math.floor(total / 60);
  const seconds = total % 60;
  return minutes > 0 ? `${minutes}m ${seconds}s` : `${seconds}s`;
}

/** A readable name for a cited source: its host, or its title when it has no URL. */
export function sourceName(source: { url: string; title?: string | undefined }): string {
  return source.url ? hostName(source.url) : source.title || "Source";
}

/** Host name of a URL; the input itself when it has none. */
export function hostName(url: string): string {
  try {
    return new URL(url).hostname || url;
  } catch {
    return url;
  }
}
