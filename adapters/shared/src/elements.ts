/**
 * Element data contract shared by every AIUX element library.
 *
 * Source of truth for web, SwiftUI (`AIE<Name>Data`), Compose (`AIE<Name>Data`)
 * and Expo. Native models mirror these shapes field for field (camelCase wire
 * names). Decoders ignore unknown fields, default missing optional fields, and
 * map unknown enum values to the first documented value.
 */

export type StepStatus = 'pending' | 'running' | 'complete' | 'error';
export type ChatStatus = 'ready' | 'submitted' | 'streaming' | 'error';
export type ToolState =
  | 'input-streaming'
  | 'input-available'
  | 'approval-requested'
  | 'approval-responded'
  | 'output-available'
  | 'output-error'
  | 'output-denied';
export type Align = 'start' | 'end';

/** Every interaction leaves an element as `{ action, payload }`. */
export interface ElementEvent {
  action: string;
  payload: Record<string, unknown>;
}

export interface SourceData {
  id: string;
  url: string;
  /** Falls back to the URL host name. */
  title?: string;
  quote?: string;
}

export interface AttachmentData {
  id: string;
  name: string;
  mediaType?: string;
  url?: string;
  sizeBytes?: number;
  state?: 'done' | 'idle' | 'uploading' | 'processing' | 'error';
  /** 0..1 while uploading. */
  progress?: number;
  errorText?: string;
}

export interface ChainOfThoughtStepData {
  id: string;
  title: string;
  status: StepStatus;
  detail?: string;
  /** Rendered as secondary badges, e.g. host names. */
  results?: string[];
}
export interface ChainOfThoughtData {
  steps: ChainOfThoughtStepData[];
  running?: boolean;
  /** Defaults to "Researching" / "Researched in N steps". */
  title?: string;
  defaultOpen?: boolean;
}

export interface CheckpointData {
  id: string;
  label: string;
}

export interface ConfirmationData {
  /** Approval id echoed back in `aiux.approval.resolve`. */
  id: string;
  title: string;
  description?: string;
  state: 'approval-requested' | 'approval-responded' | 'output-available' | 'output-denied';
  approved?: boolean;
  /** Replaces "Approved" / "Denied" on the resolved trace line, e.g. "Expired". */
  resolvedLabel?: string;
  /** The tool that runs on approval, when the approval gates a tool. */
  toolName?: string;
  /** What runs on approval, shown above Deny / Approve while the approval is requested. */
  input?: unknown;
}

export interface ContextData {
  usedTokens: number;
  maxTokens: number;
  inputTokens?: number;
  outputTokens?: number;
  reasoningTokens?: number;
  cachedTokens?: number;
  costUsd?: number;
  modelId?: string;
}

export interface FileTreeData {
  entries: { path: string; kind: 'file' | 'folder' }[];
  selectedPath?: string;
  /** Folder paths open on first render. Absent means all folders open. */
  defaultExpanded?: string[];
}

export interface InlineCitationData {
  /** Sentence the citation belongs to. */
  text?: string;
  sources: SourceData[];
}

export interface MessageData {
  id: string;
  role: 'assistant' | 'user' | 'system';
  /** Markdown. */
  text: string;
  streaming?: boolean;
  attachments?: AttachmentData[];
  header?: string;
  footer?: string;
  avatarUrl?: string;
  avatarName?: string;
  /** Footer action buttons, in order. */
  actions?: ('copy' | 'retry' | 'good' | 'bad' | 'edit')[];
  feedback?: 'good' | 'bad';
  errorText?: string;
}

export interface ModelSelectorData {
  models: { id: string; name: string; provider?: string; description?: string }[];
  selectedModelId: string;
  efforts?: { id: string; label: string }[];
  selectedEffortId?: string;
}

export interface PlanData {
  title: string;
  description?: string;
  streaming?: boolean;
  steps: { id: string; title: string; status: StepStatus; detail?: string }[];
  defaultOpen?: boolean;
}

export interface PromptInputData {
  /** Initial or host-controlled text. */
  value?: string;
  placeholder?: string;
  status?: ChatStatus;
  attachments?: AttachmentData[];
  canAttach?: boolean;
  disabled?: boolean;
  modelSelector?: ModelSelectorData;
}

export interface QueueData {
  items: {
    id: string;
    title: string;
    status: 'pending' | 'in_progress' | 'completed';
    description?: string;
  }[];
  /** The chat is streaming, so `in_progress` items show as running. */
  streaming?: boolean;
}

export interface ReasoningData {
  text: string;
  streaming?: boolean;
  durationMs?: number;
  /** Absent: open while streaming, closed after. The reader's toggle wins. */
  defaultOpen?: boolean;
}

export interface SourcesData {
  sources: SourceData[];
  defaultOpen?: boolean;
}

export interface StackFrameData {
  functionName?: string;
  file?: string;
  line?: number;
  column?: number;
  /** Framework or dependency frame; rendered dimmed. */
  internal?: boolean;
}
export interface StackTraceData {
  errorType?: string;
  message: string;
  frames: StackFrameData[];
  raw?: string;
  defaultOpen?: boolean;
}

export interface SubagentData {
  name: string;
  status: StepStatus;
  model?: string;
  durationMs?: number;
  task?: string;
  tools?: string[];
  calls?: { id: string; title: string; status: StepStatus }[];
  output?: string;
  defaultOpen?: boolean;
}

export interface SuggestionData {
  suggestions: { id: string; label: string; prompt?: string }[];
}

export interface TaskData {
  title: string;
  status: StepStatus;
  items: {
    id: string;
    title: string;
    status: StepStatus;
    icon?: 'none' | 'search' | 'file';
    files?: string[];
  }[];
  defaultOpen?: boolean;
}

export interface TerminalData {
  command?: string;
  /** May contain ANSI SGR colour codes. */
  output: string;
  status: 'running' | 'done' | 'error';
  exitCode?: number;
  defaultOpen?: boolean;
}

export interface TestCaseData {
  name: string;
  status: 'passed' | 'failed' | 'skipped' | 'running';
  durationMs?: number;
  errorMessage?: string;
  errorStack?: string;
}
export interface TestResultsData {
  suites: { name: string; tests: TestCaseData[] }[];
  durationMs?: number;
  defaultOpen?: boolean;
}

export interface ToolData {
  id: string;
  name: string;
  state: ToolState;
  /** Overrides the derived "Running x" / "Ran x" title. */
  title?: string;
  input?: unknown;
  output?: unknown;
  errorText?: string;
  /** The chat is still streaming. A pending input after it stops is a failure. */
  streaming?: boolean;
  approval?: { id: string; title?: string; description?: string };
  defaultOpen?: boolean;
}

export type ChatPartData =
  | { type: 'text'; id: string; text: string }
  | ({ type: 'reasoning'; id: string } & ReasoningData)
  | ({ type: 'tool' } & ToolData)
  | ({ type: 'chain-of-thought'; id: string } & ChainOfThoughtData)
  | ({ type: 'checkpoint' } & CheckpointData)
  | ({ type: 'confirmation' } & ConfirmationData)
  | ({ type: 'context'; id: string } & ContextData)
  | ({ type: 'file-tree'; id: string } & FileTreeData)
  | ({ type: 'inline-citation'; id: string } & InlineCitationData)
  | ({ type: 'plan'; id: string } & PlanData)
  | ({ type: 'queue'; id: string } & QueueData)
  | ({ type: 'sources'; id: string } & SourcesData)
  | ({ type: 'stack-trace'; id: string } & StackTraceData)
  | ({ type: 'subagent'; id: string } & SubagentData)
  | ({ type: 'suggestion'; id: string } & SuggestionData)
  | ({ type: 'task'; id: string } & TaskData)
  | ({ type: 'terminal'; id: string } & TerminalData)
  | ({ type: 'test-results'; id: string } & TestResultsData);

export interface ChatData {
  messages: (Omit<MessageData, 'text'> & { text?: string; parts?: ChatPartData[] })[];
  input?: PromptInputData;
  status?: ChatStatus;
  emptyTitle?: string;
  emptyDescription?: string;
}
