import type { ElementEvent } from "@beyond-digital/aiux-protocol-types/elements";

/** `{ action, payloadJson }` as the native element view reports it. */
export interface NativeElementEvent {
  action: string;
  payloadJson?: string | undefined;
}

/** `{ width, height }` of the element content, in density-independent points. */
export interface NativeContentSizeEvent {
  width: number;
  height: number;
}

/** A missing, malformed or non-object payload becomes `{}`. */
export function parseElementEvent(event: NativeElementEvent): ElementEvent {
  let payload: unknown;
  try {
    payload = JSON.parse(event.payloadJson ?? "{}");
  } catch {
    payload = undefined;
  }
  return {
    action: event.action,
    payload:
      typeof payload === "object" && payload !== null && !Array.isArray(payload)
        ? (payload as Record<string, unknown>)
        : {},
  };
}

/** The reported content height, or `undefined` when it is unusable. */
export function parseContentHeight(
  event: NativeContentSizeEvent,
): number | undefined {
  const { height } = event;
  return Number.isFinite(height) && height >= 0 ? height : undefined;
}
