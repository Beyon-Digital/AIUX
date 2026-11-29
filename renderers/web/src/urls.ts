/**
 * URL allowlists for agent-supplied data (docs/PLAN.md §23).
 */

// `aiux:` is the protocol's own host-mediated scheme (attachments, context
// chips); everything script-capable (`javascript:`, `data:`, `vbscript:`) drops.
const SAFE_URL = /^(aiux:|https?:|mailto:|tel:|#|\/|\.\/|\.\.\/)/i;

/** Drop non-web / script-capable URL schemes (`javascript:`, `data:`, `vbscript:`). */
export function safeUrl(url: string): string {
  const trimmed = url.trim();
  return SAFE_URL.test(trimmed) ? trimmed : "";
}

/** Image sources: same allowlist plus inline `data:image/*` and
 * host-mediated `aiux:` URIs (attachment fixtures use them). */
const SAFE_IMG = /^(aiux:|data:image\/|https?:|#|\/|\.\/|\.\.\/)/i;
export function safeImageSrc(url: string): string {
  const trimmed = url.trim();
  return SAFE_IMG.test(trimmed) ? trimmed : "";
}
