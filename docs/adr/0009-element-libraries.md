# ADR 0009: Composable element libraries and element-level Expo views

- Status: Accepted
- Date: 2026-11-28
- Amends: ADR 0002

## Context

Hosts need the shadcn AI Elements set as native building blocks they can
compose themselves, not only as one session-driven conversation.

## Decision

- Each platform ships an element library that does not depend on the Rust core:
  `AIUXElements` (SwiftUI), `aiux-elements` (Compose) and the shadcn-based
  elements in `@beyond-digital/aiux-web`.
- Every element has a serialisable data model (contract in
  `adapters/shared/src/elements.ts`), composable slot components, and a data
  view `(data, onEvent)`.
- The session-driven `AIConversation` maps protocol parts onto element data and
  renders with the same libraries.
- Expo mounts one generic native element view per element instance, fed by JSON
  props and reporting JSON events. It does not nest React Native children
  inside native views. Expo web renders the web elements.
- Colours, spacing, type and motion come from `design/tokens/aiux.tokens.json`.
  Native shimmer and scroll fade use gradients; this is the one allowed
  exception to the no-gradient rule, and shimmer stops under reduced motion.

## Consequences

- ADR 0002's single-boundary rule now means one boundary per element or
  conversation, never fine-grained interleaving.
- Prefer `AIConversation` for long transcripts; many native views in a React
  Native list cost more.
- Minimum iOS becomes 18.
