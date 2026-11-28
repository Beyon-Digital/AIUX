// GENERATED FILE — DO NOT EDIT.
// Source: protocol/schemas/v1 (+ protocol/versions/v1.json).
// Regenerate with: pnpm --filter @beyond-digital/aiux-protocol-types generate
/* eslint-disable */

/**
 * The canonical event envelope. `P` defaults to a raw JSON payload for dispatch-time parsing; typed instantiations (`AiuxEvent<SessionCreated>`) are used for schema generation and typed producers.
 */
export interface RunCompletedEvent {
  /**
   * Unique event identifier — replays of a known id are ignored.
   */
  eventId: string;
  /**
   * Type-specific payload.
   */
  payload: RunCompleted;
  /**
   * Protocol version of this event.
   */
  protocolVersion?: string;
  /**
   * Monotonic sequence within the session (0-based).
   */
  sequence: number;
  /**
   * Owning session.
   */
  sessionId: string;
  /**
   * Event timestamp (ISO-8601, host-supplied — never core-generated).
   */
  timestamp: string;
  /**
   * Event type, e.g. `session.created`. Unknown values deserialize fine and fail later with `ProtocolError::Unsupported`.
   */
  type: string;
  [k: string]: unknown | undefined;
}
/**
 * `run.completed`.
 */
export interface RunCompleted {
  /**
   * Protocol version carried by the payload.
   */
  protocolVersion?: string;
  /**
   * Optional run result.
   */
  result?: unknown;
  /**
   * Run id.
   */
  runId: string;
  /**
   * Token and cost accounting, stored on the run.
   */
  usage?: Usage | null;
  [k: string]: unknown | undefined;
}
/**
 * Token and cost accounting for a run.
 */
export interface Usage {
  /**
   * Prompt tokens served from cache.
   */
  cachedTokens?: number | null;
  /**
   * Cost in US dollars.
   */
  costUsd?: number | null;
  /**
   * Prompt tokens.
   */
  inputTokens?: number | null;
  /**
   * Context window size.
   */
  maxTokens?: number | null;
  /**
   * Model that produced the usage.
   */
  modelId?: string | null;
  /**
   * Completion tokens.
   */
  outputTokens?: number | null;
  /**
   * Reasoning tokens.
   */
  reasoningTokens?: number | null;
  /**
   * Total tokens.
   */
  totalTokens?: number | null;
  [k: string]: unknown | undefined;
}
