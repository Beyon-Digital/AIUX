// GENERATED FILE — DO NOT EDIT.
// Source: protocol/schemas/v1 (+ protocol/versions/v1.json).
// Regenerate with: pnpm --filter @beyond-digital/aiux-protocol-types generate
/* eslint-disable */

/**
 * A typed part within a message (all 21 protocol part kinds; plan §3, ADR 0008). Serialized internally tagged: `{"type": "text", "text": "..."}`.
 */
export type Part =
  | {
      /**
       * Stable part identifier within its message.
       */
      id: string;
      /**
       * Text content; `text.delta` events append here.
       */
      text: string;
      type: "text";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Stable part identifier within its message.
       */
      id: string;
      /**
       * Markdown source; `text.delta` events append here.
       */
      markdown: string;
      type: "markdown";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Code source.
       */
      code: string;
      /**
       * Stable part identifier within its message.
       */
      id: string;
      /**
       * Language hint.
       */
      language?: string | null;
      type: "code";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Image attachment.
       */
      attachment: Attachment;
      /**
       * Stable part identifier within its message.
       */
      id: string;
      type: "image";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Attachment reference.
       */
      attachment: Attachment;
      /**
       * Stable part identifier within its message.
       */
      id: string;
      type: "attachment";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Citation.
       */
      citation: Citation;
      /**
       * Stable part identifier within its message.
       */
      id: string;
      type: "citation";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Stable part identifier within its message.
       */
      id: string;
      /**
       * Referenced tool id.
       */
      toolId: string;
      type: "tool";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Referenced approval id.
       */
      approvalId: string;
      /**
       * Stable part identifier within its message.
       */
      id: string;
      type: "approval";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Referenced artifact id.
       */
      artifactId: string;
      /**
       * Stable part identifier within its message.
       */
      id: string;
      type: "artifact";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Stable part identifier within its message.
       */
      id: string;
      /**
       * Severity level.
       */
      level?: StatusLevel | null;
      /**
       * Status text.
       */
      text: string;
      type: "status";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Stable part identifier within its message.
       */
      id: string;
      /**
       * Progress value.
       */
      progress: Progress;
      type: "progress";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Stable part identifier within its message.
       */
      id: string;
      /**
       * Referenced surface id.
       */
      surfaceId: string;
      type: "surface";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * The error.
       */
      error: AiuxError;
      /**
       * Stable part identifier within its message.
       */
      id: string;
      type: "error";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Time spent reasoning, in milliseconds.
       */
      durationMs?: number | null;
      /**
       * Stable part identifier within its message.
       */
      id: string;
      /**
       * Streaming state.
       */
      state?: ReasoningState | null;
      /**
       * Reasoning text; `text.delta` events append here.
       */
      text: string;
      type: "reasoning";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Longer description.
       */
      description?: string | null;
      /**
       * Elapsed time in milliseconds.
       */
      durationMs?: number | null;
      /**
       * Stable part identifier within its message.
       */
      id: string;
      /**
       * Ordered steps.
       */
      items: StepItem[];
      /**
       * Model running a subagent.
       */
      model?: string | null;
      /**
       * Subagent output text.
       */
      output?: string | null;
      /**
       * Overall status.
       */
      status?: StepStatus | null;
      /**
       * Subagent task description.
       */
      task?: string | null;
      /**
       * Title (a subagent's name).
       */
      title?: string | null;
      /**
       * Tools available to a subagent.
       */
      tools?: string[];
      type: "steps";
      /**
       * Presentation variant.
       */
      variant: StepsVariant;
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Stable part identifier within its message.
       */
      id: string;
      /**
       * Checkpoint label.
       */
      label: string;
      type: "checkpoint";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Stable part identifier within its message.
       */
      id: string;
      /**
       * Ordered suggestions.
       */
      items: SuggestionItem[];
      type: "suggestions";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Entries in display order.
       */
      entries: FileTreeEntry[];
      /**
       * Stable part identifier within its message.
       */
      id: string;
      /**
       * Selected path.
       */
      selectedPath?: string | null;
      type: "fileTree";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Error class name.
       */
      errorType?: string | null;
      /**
       * Frames, innermost first as the producer reports them.
       */
      frames: StackFrame[];
      /**
       * Stable part identifier within its message.
       */
      id: string;
      /**
       * Error message.
       */
      message: string;
      /**
       * Unparsed trace text.
       */
      raw?: string | null;
      type: "stackTrace";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Command line.
       */
      command?: string | null;
      /**
       * Process exit code.
       */
      exitCode?: number | null;
      /**
       * Stable part identifier within its message.
       */
      id: string;
      /**
       * Output, possibly with ANSI SGR codes; `text.delta` events append here.
       */
      output: string;
      /**
       * Command status.
       */
      status: TerminalStatus;
      type: "terminal";
      [k: string]: unknown | undefined;
    }
  | {
      /**
       * Total run time in milliseconds.
       */
      durationMs?: number | null;
      /**
       * Stable part identifier within its message.
       */
      id: string;
      /**
       * Suites in run order.
       */
      suites: TestSuite[];
      type: "testResults";
      [k: string]: unknown | undefined;
    };
/**
 * Upload/processing state of an attachment.
 */
export type AttachmentState = "idle" | "uploading" | "processing" | "error" | "done";
/**
 * Severity for `status` parts.
 */
export type StatusLevel = "info" | "success" | "warning" | "error";
/**
 * Streaming state of a `reasoning` part.
 */
export type ReasoningState = "streaming" | "done";
/**
 * Progress of a step, plan, task or subagent.
 */
export type StepStatus = "pending" | "running" | "complete" | "error";
/**
 * Presentation of a `steps` part.
 */
export type StepsVariant = "chainOfThought" | "plan" | "task" | "queue" | "subagent";
/**
 * Kind of a file tree entry.
 */
export type FileTreeEntryKind = "file" | "folder";
/**
 * Lifecycle status of a `terminal` part.
 */
export type TerminalStatus = "running" | "done" | "error";
/**
 * Outcome of one test case.
 */
export type TestStatus = "passed" | "failed" | "skipped" | "running";
/**
 * Message author role.
 */
export type MessageRole = "user" | "assistant" | "system" | "tool";
/**
 * Message lifecycle status.
 */
export type MessageStatus = "streaming" | "complete" | "failed" | "cancelled";

/**
 * The canonical event envelope. `P` defaults to a raw JSON payload for dispatch-time parsing; typed instantiations (`AiuxEvent<SessionCreated>`) are used for schema generation and typed producers.
 */
export interface MessageCreatedEvent {
  /**
   * Unique event identifier — replays of a known id are ignored.
   */
  eventId: string;
  /**
   * Type-specific payload.
   */
  payload: MessageCreated;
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
 * `message.created`.
 */
export interface MessageCreated {
  /**
   * The message.
   */
  message: Message;
  /**
   * Protocol version carried by the payload.
   */
  protocolVersion?: string;
  [k: string]: unknown | undefined;
}
/**
 * A session message composed of typed parts.
 */
export interface Message {
  /**
   * Creation timestamp (ISO-8601, host-supplied).
   */
  createdAt?: string | null;
  /**
   * Stable identifier.
   */
  id: string;
  /**
   * Free-form host metadata.
   */
  metadata?: unknown;
  /**
   * Ordered parts.
   */
  parts?: Part[];
  /**
   * Author role.
   */
  role: MessageRole;
  /**
   * Lifecycle status.
   */
  status?: MessageStatus | null;
  [k: string]: unknown | undefined;
}
/**
 * A file/media reference carried by parts or messages.
 */
export interface Attachment {
  /**
   * Why the upload or processing failed.
   */
  errorText?: string | null;
  /**
   * Stable identifier.
   */
  id?: string | null;
  /**
   * MIME type.
   */
  mimeType?: string | null;
  /**
   * File name.
   */
  name?: string | null;
  /**
   * Upload progress, `0.0..=1.0` (enforced by the reducer on parts).
   */
  progress?: number | null;
  /**
   * Size in bytes.
   */
  sizeBytes?: number | null;
  /**
   * Upload/processing state.
   */
  state?: AttachmentState | null;
  /**
   * Resource URI (host-mediated).
   */
  uri?: string | null;
  [k: string]: unknown | undefined;
}
/**
 * A source citation.
 */
export interface Citation {
  /**
   * Stable identifier.
   */
  id?: string | null;
  /**
   * Quoted snippet.
   */
  snippet?: string | null;
  /**
   * Origin identifier (index, tool, document store, ...).
   */
  source?: string | null;
  /**
   * Source title.
   */
  title?: string | null;
  /**
   * Source URI.
   */
  uri?: string | null;
  [k: string]: unknown | undefined;
}
/**
 * Normalized progress value.
 */
export interface Progress {
  /**
   * Units complete.
   */
  current?: number | null;
  /**
   * Progress label.
   */
  label?: string | null;
  /**
   * Total units.
   */
  total?: number | null;
  [k: string]: unknown | undefined;
}
/**
 * Structured error payload (entity name `error` on the wire).
 */
export interface AiuxError {
  /**
   * Stable machine-readable code.
   */
  code: string;
  /**
   * Additional detail for debugging.
   */
  detail?: unknown;
  /**
   * Human-readable message.
   */
  message: string;
  /**
   * Whether the operation may be retried.
   */
  retryable?: boolean | null;
  [k: string]: unknown | undefined;
}
/**
 * One entry of a `steps` part; may nest further steps.
 */
export interface StepItem {
  /**
   * Longer description.
   */
  detail?: string | null;
  /**
   * Files the step touched.
   */
  files?: string[];
  /**
   * Icon hint (`none`, `search`, `file`).
   */
  icon?: string | null;
  /**
   * Stable identifier.
   */
  id: string;
  /**
   * Nested steps.
   */
  items?: StepItem[];
  /**
   * Result labels, e.g. host names.
   */
  results?: string[];
  /**
   * Step status.
   */
  status: StepStatus;
  /**
   * Step title.
   */
  title: string;
  [k: string]: unknown | undefined;
}
/**
 * One suggested follow-up.
 */
export interface SuggestionItem {
  /**
   * Stable identifier.
   */
  id: string;
  /**
   * Display label.
   */
  label: string;
  /**
   * Prompt to send; the renderer falls back to `label`.
   */
  prompt?: string | null;
  [k: string]: unknown | undefined;
}
/**
 * One path in a `fileTree` part.
 */
export interface FileTreeEntry {
  /**
   * File or folder.
   */
  kind: FileTreeEntryKind;
  /**
   * Slash-separated path.
   */
  path: string;
  [k: string]: unknown | undefined;
}
/**
 * One frame of a `stackTrace` part.
 */
export interface StackFrame {
  /**
   * Column number.
   */
  column?: number | null;
  /**
   * Source file.
   */
  file?: string | null;
  /**
   * Function name.
   */
  functionName?: string | null;
  /**
   * Framework or dependency frame.
   */
  internal?: boolean | null;
  /**
   * Line number.
   */
  line?: number | null;
  [k: string]: unknown | undefined;
}
/**
 * A named group of test cases.
 */
export interface TestSuite {
  /**
   * Suite name.
   */
  name: string;
  /**
   * Test cases.
   */
  tests: TestCase[];
  [k: string]: unknown | undefined;
}
/**
 * One test case.
 */
export interface TestCase {
  /**
   * Run time in milliseconds.
   */
  durationMs?: number | null;
  /**
   * Failure message.
   */
  errorMessage?: string | null;
  /**
   * Failure stack.
   */
  errorStack?: string | null;
  /**
   * Test name.
   */
  name: string;
  /**
   * Outcome.
   */
  status: TestStatus;
  [k: string]: unknown | undefined;
}
