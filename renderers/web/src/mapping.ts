/**
 * Pure mapping from a session snapshot to the element data contract
 * (`@beyond-digital/aiux-protocol-types/elements`).
 *
 * Kinds without an element (artifact, status, progress, surface, error, unknown
 * kinds and dangling references) stay in place as `aiux` passthrough parts,
 * which `AIConversation` draws with the protocol renderers. The element
 * `ChatView` ignores them.
 */

import type {
  AttachmentData,
  ChatData,
  ChatPartData,
  ChatStatus,
  PromptInputData,
  SourceData,
  ToolState,
} from "@beyond-digital/aiux-protocol-types/elements";
import { capabilityResolver } from "./context.js";
import type {
  AiuxPart,
  AiuxSnapshot,
  Approval,
  Attachment,
  Capability,
  Citation,
  Message,
  MessageStatus,
  Run,
  StepItem,
  StepsPart,
  StepStatus,
  Tool,
} from "./types.js";
import { safeImageSrc, safeUrl } from "./urls.js";

/** A protocol part drawn by the protocol renderers instead of an element. */
export type AiuxPassthroughPartData = {
  type: "aiux";
  id: string;
  part: AiuxPart;
};

/**
 * A text part with the web renderer's markdown switch: `true` shows it as
 * written, `false` forces markdown, absent follows the message role.
 */
type AiuxTextPartData = Extract<ChatPartData, { type: "text" }> & {
  literal?: boolean;
};

export type AiuxChatPartData =
  | ChatPartData
  | AiuxTextPartData
  | AiuxPassthroughPartData;

export type AiuxChatMessageData = Omit<
  ChatData["messages"][number],
  "parts"
> & {
  parts: AiuxChatPartData[];
  /** Protocol message status. */
  status?: MessageStatus;
};

/** `ChatData` plus passthrough parts and the entities no message refers to. */
export type AiuxChatData = Omit<ChatData, "messages" | "input" | "status"> & {
  messages: AiuxChatMessageData[];
  /** Tools, approvals, artifacts and surfaces outside every message. */
  activity: AiuxChatPartData[];
  input: PromptInputData;
  status: ChatStatus;
};

export interface ToChatDataOptions {
  /** Merged over the session's capabilities; these win. */
  capabilities?: readonly Capability[] | undefined;
}

export function isPassthroughPart(part: {
  type: string;
}): part is AiuxPassthroughPartData {
  return part.type === "aiux";
}

type Part<T extends ChatPartData["type"]> = Extract<ChatPartData, { type: T }>;

/** Drops absent (`undefined` or wire `null`) fields. */
function defined<T extends object>(value: {
  [K in keyof T]: T[K] | null | undefined;
}): T {
  return Object.fromEntries(
    Object.entries(value).filter(([, v]) => v !== undefined && v !== null),
  ) as T;
}

/* ── Steps ────────────────────────────────────────────────────────────── */

/** Elements draw one level, so nested steps follow their parent. */
function flattenSteps(items: readonly StepItem[] | undefined): StepItem[] {
  return (items ?? []).flatMap((item) => [item, ...flattenSteps(item.items)]);
}

function overallStatus(part: StepsPart, items: StepItem[]): StepStatus {
  if (part.status) return part.status;
  if (items.some((i) => i.status === "running")) return "running";
  if (items.some((i) => i.status === "error")) return "error";
  return items.length > 0 && items.every((i) => i.status === "complete")
    ? "complete"
    : "pending";
}

function stepsPart(
  part: StepsPart,
  streaming: boolean | undefined,
): ChatPartData | undefined {
  const items = flattenSteps(part.items);
  const status = overallStatus(part, items);
  const { id } = part;
  switch (part.variant) {
    case "chainOfThought":
      return defined<Part<"chain-of-thought">>({
        type: "chain-of-thought",
        id,
        title: part.title,
        running: status === "running",
        steps: items.map((i) =>
          defined<Part<"chain-of-thought">["steps"][number]>({
            id: i.id,
            title: i.title,
            status: i.status,
            detail: i.detail,
            results: i.results,
          }),
        ),
      });
    case "plan":
      return defined<Part<"plan">>({
        type: "plan",
        id,
        title: part.title ?? "Plan",
        description: part.description,
        streaming: status === "running",
        steps: items.map((i) =>
          defined<Part<"plan">["steps"][number]>({
            id: i.id,
            title: i.title,
            status: i.status,
            detail: i.detail,
          }),
        ),
        defaultOpen: undefined,
      });
    case "task":
      return defined<Part<"task">>({
        type: "task",
        id,
        title: part.title ?? "Task",
        status,
        items: items.map((i) =>
          defined<Part<"task">["items"][number]>({
            id: i.id,
            title: i.title,
            status: i.status,
            icon: i.icon as Part<"task">["items"][number]["icon"],
            files: i.files,
          }),
        ),
        defaultOpen: undefined,
      });
    case "queue":
      return defined<Part<"queue">>({
        type: "queue",
        id,
        streaming: streaming ?? status === "running",
        items: items.map((i) => {
          // A queue has no failed state, so the failure is written out.
          const description =
            i.status === "error"
              ? ["Failed", i.detail].filter(Boolean).join(": ")
              : i.detail;
          return defined<Part<"queue">["items"][number]>({
            id: i.id,
            title: i.title,
            status:
              i.status === "running"
                ? "in_progress"
                : i.status === "complete"
                  ? "completed"
                  : "pending",
            description,
          });
        }),
      });
    case "subagent":
      return defined<Part<"subagent">>({
        type: "subagent",
        id,
        name: part.title ?? "subagent",
        status,
        model: part.model,
        durationMs: part.durationMs,
        task: part.task,
        tools: part.tools,
        calls: items.map((i) => ({ id: i.id, title: i.title, status: i.status })),
        output: part.output,
        defaultOpen: undefined,
      });
    default:
      return undefined;
  }
}

/**
 * Parts that need nothing but themselves. `undefined` for every other kind,
 * including a `steps` variant this renderer does not know.
 */
export function toElementPart(
  part: AiuxPart,
  streaming?: boolean,
): ChatPartData | undefined {
  switch (part.type) {
    case "reasoning":
      return defined<Part<"reasoning">>({
        type: "reasoning",
        id: part.id,
        text: part.text ?? "",
        streaming: part.state === "streaming",
        durationMs: part.durationMs,
        defaultOpen: undefined,
      });
    case "steps":
      return stepsPart(part, streaming);
    case "checkpoint":
      return { type: "checkpoint", id: part.id, label: part.label };
    case "suggestions":
      return {
        type: "suggestion",
        id: part.id,
        suggestions: (part.items ?? []).map((i) =>
          defined<Part<"suggestion">["suggestions"][number]>({
            id: i.id,
            label: i.label,
            prompt: i.prompt,
          }),
        ),
      };
    case "fileTree":
      return defined<Part<"file-tree">>({
        type: "file-tree",
        id: part.id,
        entries: part.entries ?? [],
        selectedPath: part.selectedPath,
        defaultExpanded: undefined,
      });
    case "stackTrace":
      return defined<Part<"stack-trace">>({
        type: "stack-trace",
        id: part.id,
        errorType: part.errorType,
        message: part.message,
        frames: (part.frames ?? []).map((frame) => defined(frame)),
        raw: part.raw,
        defaultOpen: undefined,
      });
    case "terminal":
      return defined<Part<"terminal">>({
        type: "terminal",
        id: part.id,
        command: part.command,
        output: part.output ?? "",
        status: part.status,
        exitCode: part.exitCode,
        defaultOpen: undefined,
      });
    case "testResults":
      return defined<Part<"test-results">>({
        type: "test-results",
        id: part.id,
        suites: (part.suites ?? []).map((suite) => ({
          name: suite.name,
          tests: (suite.tests ?? []).map((test) => defined(test)),
        })),
        durationMs: part.durationMs,
        defaultOpen: undefined,
      });
    default:
      return undefined;
  }
}

/* ── Tools and approvals ──────────────────────────────────────────────── */

function toolState(tool: Tool, approval: Approval | undefined): ToolState {
  switch (approval?.status) {
    case "requested":
      return "approval-requested";
    case "rejected":
    case "expired":
      return "output-denied";
    case "approved":
      if (tool.status === "running") return "approval-responded";
      break;
  }
  if (tool.status === "completed") return "output-available";
  if (tool.status === "failed") return "output-error";
  return tool.input !== undefined && tool.input !== null
    ? "input-available"
    : "input-streaming";
}

/** Everything the reader needs to see before deciding. */
function approvalDescription(approval: Approval): string | undefined {
  const lines = [
    approval.description,
    approval.action ? `Runs ${approval.action.id} on approval` : undefined,
    approval.status === "requested" && approval.expiresAt
      ? `Expires ${approval.expiresAt}`
      : undefined,
  ].filter(Boolean);
  return lines.length > 0 ? lines.join(" · ") : undefined;
}

function confirmationPart(
  approval: Approval,
  tool: Tool | undefined,
): Part<"confirmation"> {
  const { status } = approval;
  const state: Part<"confirmation">["state"] =
    status === "requested"
      ? "approval-requested"
      : status === "rejected" || status === "expired"
        ? "output-denied"
        : status === "approved" && tool?.status === "running"
          ? "approval-responded"
          : "output-available";
  return defined<Part<"confirmation">>({
    type: "confirmation",
    id: approval.id,
    title: approval.prompt,
    description: approvalDescription(approval),
    state,
    approved:
      status === "requested"
        ? undefined
        : status === "approved" || status === "executed",
    resolvedLabel: status === "expired" ? "Expired" : undefined,
    // With no tool, the action's payload is the only thing that shows what runs.
    input:
      tool === undefined && approval.action?.payload && Object.keys(approval.action.payload).length > 0
        ? approval.action.payload
        : undefined,
  });
}

/* ── Context ──────────────────────────────────────────────────────────── */

export interface MappingContext {
  tools: ReadonlyMap<string, Tool>;
  approvals: ReadonlyMap<string, Approval>;
  /** Tool id → the approval shown as part of that tool. */
  toolApprovals: ReadonlyMap<string, Approval>;
  /** Approvals that a tool shows, so they are not drawn on their own. */
  foldedApprovals: ReadonlySet<string>;
  /** Tools no message names, shown where their pending approval sits. */
  placedTools: ReadonlySet<string>;
  /** `tool:<id>` or `approval:<id>` → the one message part that draws it. */
  owners: ReadonlyMap<string, string>;
  /** A run or message is in progress. */
  live: boolean;
  /** `false` once the chat has stopped; `undefined` when nothing says. */
  streaming: boolean | undefined;
}

function referencedIds(messages: readonly Message[]) {
  const ids = {
    tool: new Set<string>(),
    approval: new Set<string>(),
    artifact: new Set<string>(),
    surface: new Set<string>(),
  };
  for (const message of messages) {
    for (const part of message.parts ?? []) {
      if (part.type === "tool") ids.tool.add(part.toolId);
      if (part.type === "approval") ids.approval.add(part.approvalId);
      if (part.type === "artifact") ids.artifact.add(part.artifactId);
      if (part.type === "surface") ids.surface.add(part.surfaceId);
    }
  }
  return ids;
}

const ownerRef = (messageId: string, partId: string) =>
  JSON.stringify([messageId, partId]);

/** The first part, in snapshot order, to name each tool and approval. */
function partOwners(messages: readonly Message[]): Map<string, string> {
  const owners = new Map<string, string>();
  for (const message of messages) {
    for (const part of message.parts ?? []) {
      const key =
        part.type === "tool"
          ? `tool:${part.toolId}`
          : part.type === "approval"
            ? `approval:${part.approvalId}`
            : undefined;
      if (key && !owners.has(key)) {
        owners.set(key, ownerRef(message.id, part.id));
      }
    }
  }
  return owners;
}

/** Lookups shared by every message of one snapshot. */
export function createMappingContext(snapshot: AiuxSnapshot): MappingContext {
  const messages = snapshot.messages ?? [];
  const approvals = snapshot.approvals ?? [];
  const referenced = referencedIds(messages);
  const tools = new Map((snapshot.tools ?? []).map((t) => [t.id, t]));

  const toolApprovals = new Map<string, Approval>();
  const placedTools = new Set<string>();
  for (const approval of approvals) {
    const toolId = approval.toolId;
    if (!toolId || !tools.has(toolId)) continue;
    // An approval placed in a message without its tool stays where it was put.
    if (!referenced.tool.has(toolId) && referenced.approval.has(approval.id)) {
      if (approval.status === "requested") placedTools.add(toolId);
      continue;
    }
    // A pending request wins; otherwise the latest.
    if (toolApprovals.get(toolId)?.status !== "requested") {
      toolApprovals.set(toolId, approval);
    }
  }

  const live =
    Boolean(snapshot.activeRunId) ||
    messages.some((m) => m.status === "streaming");
  const lastRun = snapshot.runs?.at(-1);

  return {
    tools,
    approvals: new Map(approvals.map((a) => [a.id, a])),
    toolApprovals,
    foldedApprovals: new Set([...toolApprovals.values()].map((a) => a.id)),
    placedTools,
    owners: partOwners(messages),
    live,
    streaming: live
      ? true
      : lastRun && lastRun.status !== "running"
        ? false
        : undefined,
  };
}

function toolParts(
  tool: Tool,
  context: MappingContext,
  approval = context.toolApprovals.get(tool.id),
  /** In a cancelled or failed message: no progress meter follows. */
  stopped = false,
): AiuxChatPartData[] {
  const state = toolState(tool, approval);
  const data = defined<Part<"tool">>({
    type: "tool",
    id: tool.id,
    name: tool.name,
    state,
    title: undefined,
    input: tool.input,
    output: tool.result,
    errorText: tool.error?.message,
    streaming: context.streaming,
    approval: approval
      ? defined<NonNullable<Part<"tool">["approval"]>>({
          id: approval.id,
          title: approval.prompt,
          description: approvalDescription(approval),
        })
      : undefined,
    defaultOpen: undefined,
  });
  if (stopped || !tool.progress || tool.status !== "running") return [data];
  if (state === "approval-requested" || state === "output-denied") return [data];
  // The tool element has no meter, so progress follows it.
  const id = `${tool.id}-progress`;
  return [
    data,
    {
      type: "aiux",
      id,
      part: { type: "progress", id, progress: tool.progress },
    },
  ];
}

/**
 * An approval drawn away from its tool's row. While it is pending the reader
 * must see what they approve, so a known tool brings its name and input.
 */
function approvalParts(
  approval: Approval,
  context: MappingContext,
): AiuxChatPartData[] {
  const tool = approval.toolId
    ? context.tools.get(approval.toolId)
    : undefined;
  if (!tool || approval.status !== "requested") {
    return [confirmationPart(approval, tool)];
  }
  // The tool may have a row of its own, so the id names the approval too.
  return toolParts(tool, context, approval).map((part) =>
    part.type === "tool" ? { ...part, id: `${tool.id}:${approval.id}` } : part,
  );
}

/* ── Citations and attachments ────────────────────────────────────────── */

function sourceData(citation: Citation, partId: string): SourceData {
  const url = citation.uri ? safeUrl(citation.uri) : "";
  return defined<SourceData>({
    id: citation.id ?? partId,
    url,
    // Without a link there is no host name to fall back to.
    title: citation.title ?? (url ? undefined : (citation.source ?? "Source")),
    quote: citation.snippet,
  });
}

function attachmentData(
  attachment: Attachment,
  partId: string,
  image: boolean,
): AttachmentData {
  const mediaType = attachment.mimeType ?? (image ? "image/*" : undefined);
  const sanitize = mediaType?.startsWith("image/") ? safeImageSrc : safeUrl;
  const url = attachment.uri ? sanitize(attachment.uri) : "";
  return defined<AttachmentData>({
    id: attachment.id ?? partId,
    name: attachment.name ?? (image ? "Image" : "Attachment"),
    mediaType,
    url: url || undefined,
    sizeBytes: attachment.sizeBytes,
    state: attachment.state,
    progress: attachment.progress,
    errorText: attachment.errorText,
  });
}

function fencedCode(code: string, language: string | undefined): string {
  const runs = code.match(/`+/g) ?? [];
  const fence = "`".repeat(Math.max(3, ...runs.map((r) => r.length + 1)));
  const info = (language ?? "").replace(/[`\s]/g, "");
  return `${fence}${info}\n${code.replace(/\n$/, "")}\n${fence}`;
}

const CITE_LINK = /(\]\(\s*<?aiux-cite:)([^)\s>]+)/g;

/* ── Stopped replies ──────────────────────────────────────────────────── */

const halted = <S,>(status: S) => (status === "running" ? "pending" : status);

/**
 * A part of a cancelled or failed message, with nothing left spinning: nothing
 * streams, running steps and tasks are pending, a running terminal has failed
 * and running tests are skipped.
 */
function settled(part: AiuxChatPartData): AiuxChatPartData {
  switch (part.type) {
    case "reasoning":
      return { ...part, streaming: false };
    case "tool":
      return {
        ...part,
        streaming: false,
        // "Approved and running" has no stopped form of its own.
        state:
          part.state !== "approval-responded"
            ? part.state
            : part.input === undefined
              ? "input-streaming"
              : "input-available",
      };
    case "confirmation":
      return part.state === "approval-responded"
        ? { ...part, state: "output-available" }
        : part;
    case "chain-of-thought":
      return {
        ...part,
        running: false,
        steps: part.steps.map((s) => ({ ...s, status: halted(s.status) })),
      };
    case "plan":
      return {
        ...part,
        streaming: false,
        steps: part.steps.map((s) => ({ ...s, status: halted(s.status) })),
      };
    case "task":
      return {
        ...part,
        status: halted(part.status),
        items: part.items.map((i) =>
          i.status === "running" ? { ...i, status: "pending" } : i,
        ),
      };
    case "queue":
      return {
        ...part,
        streaming: false,
        items: part.items.map((i) =>
          i.status === "in_progress" ? { ...i, status: "pending" } : i,
        ),
      };
    case "subagent":
      return {
        ...part,
        status: halted(part.status),
        calls: (part.calls ?? []).map((c) => ({ ...c, status: halted(c.status) })),
      };
    case "terminal":
      return part.status === "running" ? { ...part, status: "error" } : part;
    case "test-results":
      return {
        ...part,
        suites: part.suites.map((suite) => ({
          ...suite,
          tests: suite.tests.map((t) =>
            t.status === "running" ? { ...t, status: "skipped" } : t,
          ),
        })),
      };
    default:
      return part;
  }
}

/* ── Messages ─────────────────────────────────────────────────────────── */

const ROLE_HEADER: Partial<Record<Message["role"], string>> = {
  system: "System",
  tool: "Tool",
};

/** One protocol message as element data. */
export function toChatMessage(
  message: Message,
  context: MappingContext,
): AiuxChatMessageData {
  const source = message.parts ?? [];
  const stopped = message.status === "cancelled" || message.status === "failed";
  const parts: AiuxChatPartData[] = [];
  const attachments: AttachmentData[] = [];
  /** Citation ids dropped as duplicates → the id that stayed. */
  const aliases = new Map<string, string>();
  const seen = new Set<string>();
  /** True for the one part in the snapshot that draws this entity. */
  const once = (key: string, partId: string) => {
    const owner = context.owners.get(key);
    if (owner !== undefined && owner !== ownerRef(message.id, partId)) {
      return false;
    }
    return !seen.has(key) && Boolean(seen.add(key));
  };
  // Only the assistant writes markdown.
  const literal = message.role !== "assistant";
  const passthrough = (part: AiuxPart) =>
    parts.push({ type: "aiux", id: part.id, part });
  let run: { sources: SourceData[]; byUrl: Map<string, string> } | undefined;

  for (const part of source) {
    if (part.type === "citation") {
      const data = sourceData(part.citation ?? {}, part.id);
      if (!run) {
        run = { sources: [], byUrl: new Map() };
        parts.push({ type: "sources", id: part.id, sources: run.sources });
      }
      const kept = data.url ? run.byUrl.get(data.url) : undefined;
      if (kept !== undefined) {
        aliases.set(data.id, kept);
      } else {
        run.byUrl.set(data.url, data.id);
        run.sources.push(data);
      }
      continue;
    }
    run = undefined;

    switch (part.type) {
      case "text":
        parts.push({
          type: "text",
          id: part.id,
          text: part.text ?? "",
          literal: true,
        });
        break;
      case "markdown":
        parts.push({
          type: "text",
          id: part.id,
          text: part.markdown ?? "",
          ...(literal ? { literal } : {}),
        });
        break;
      case "code":
        parts.push({
          type: "text",
          id: part.id,
          text: fencedCode(part.code ?? "", part.language),
          // The fence is ours and its content stays literal inside it.
          ...(literal ? { literal: false } : {}),
        });
        break;
      case "image":
      case "attachment":
        attachments.push(
          attachmentData(part.attachment ?? {}, part.id, part.type === "image"),
        );
        break;
      case "tool": {
        const tool = context.tools.get(part.toolId);
        if (!tool) passthrough(part);
        else if (once(`tool:${tool.id}`, part.id)) {
          parts.push(...toolParts(tool, context, undefined, stopped));
        }
        break;
      }
      case "approval": {
        const approval = context.approvals.get(part.approvalId);
        if (!approval) passthrough(part);
        else if (
          !context.foldedApprovals.has(approval.id) &&
          once(`approval:${approval.id}`, part.id)
        ) {
          parts.push(...approvalParts(approval, context));
        }
        break;
      }
      default: {
        const element = toElementPart(part, context.streaming);
        if (element) parts.push(element);
        else passthrough(part);
      }
    }
  }

  if (aliases.size > 0) {
    for (const part of parts) {
      if (part.type !== "text" || ("literal" in part && part.literal)) continue;
      part.text = part.text.replace(
        CITE_LINK,
        (match, prefix: string, id: string) => {
          const kept = aliases.get(id);
          return kept === undefined
            ? match
            : `${prefix}${encodeURIComponent(kept)}`;
        },
      );
    }
  }

  const failedSilently =
    message.status === "failed" && !source.some((p) => p.type === "error");

  return defined<AiuxChatMessageData>({
    id: message.id,
    role: message.role === "tool" ? "assistant" : message.role,
    status: message.status,
    parts: stopped ? parts.map(settled) : parts,
    text: undefined,
    streaming: message.status === "streaming" ? true : undefined,
    attachments: attachments.length > 0 ? attachments : undefined,
    header: ROLE_HEADER[message.role],
    footer: message.status === "cancelled" ? "Stopped" : undefined,
    errorText: failedSilently ? "Response failed" : undefined,
    avatarUrl: undefined,
    avatarName: undefined,
    actions: undefined,
    feedback: undefined,
  });
}

/* ── Snapshot ─────────────────────────────────────────────────────────── */

/** Context-window usage of the latest run that reports it. */
function contextPart(
  runs: readonly Run[] | undefined,
): Part<"context"> | undefined {
  const run = [...(runs ?? [])].reverse().find((r) => r.usage);
  const usage = run?.usage;
  // Without a window size there is no percentage to show.
  if (!run || !usage?.maxTokens) return undefined;
  return defined<Part<"context">>({
    type: "context",
    id: `context-${run.id}`,
    usedTokens:
      usage.totalTokens ??
      (usage.inputTokens ?? 0) + (usage.outputTokens ?? 0),
    maxTokens: usage.maxTokens,
    inputTokens: usage.inputTokens,
    outputTokens: usage.outputTokens,
    reasoningTokens: usage.reasoningTokens,
    cachedTokens: usage.cachedTokens,
    costUsd: usage.costUsd,
    modelId: usage.modelId,
  });
}

function activityParts(
  snapshot: AiuxSnapshot,
  context: MappingContext,
): AiuxChatPartData[] {
  const referenced = referencedIds(snapshot.messages ?? []);
  const passthrough = (part: AiuxPart): AiuxPassthroughPartData => ({
    type: "aiux",
    id: part.id,
    part,
  });
  return [
    // The context maps hold each id once.
    ...[...context.tools.values()]
      .filter(
        (t) =>
          !referenced.tool.has(t.id) &&
          (context.toolApprovals.has(t.id) || !context.placedTools.has(t.id)),
      )
      .flatMap((t) => toolParts(t, context)),
    ...[...context.approvals.values()]
      .filter(
        (a) =>
          !referenced.approval.has(a.id) && !context.foldedApprovals.has(a.id),
      )
      .flatMap((a) => approvalParts(a, context)),
    ...(snapshot.artifacts ?? [])
      .filter((a) => !referenced.artifact.has(a.id))
      .map((a) =>
        passthrough({
          type: "artifact",
          id: `activity-artifact-${a.id}`,
          artifactId: a.id,
        }),
      ),
    ...(snapshot.surfaces ?? [])
      .filter((s) => !referenced.surface.has(s.id))
      .map((s) =>
        passthrough({
          type: "surface",
          id: `activity-surface-${s.id}`,
          surfaceId: s.id,
        }),
      ),
  ];
}

/** A session snapshot as chat data. Never mutates the snapshot. */
export function toChatData(
  snapshot: AiuxSnapshot,
  options: ToChatDataOptions = {},
): AiuxChatData {
  const context = createMappingContext(snapshot);
  const messages = (snapshot.messages ?? []).map((m) =>
    toChatMessage(m, context),
  );

  // On a reply that has finished: a streaming one still needs "Thinking".
  const usage = contextPart(snapshot.runs);
  const reply = [...messages]
    .reverse()
    .find((m) => m.role === "assistant" && !m.streaming);
  if (usage) reply?.parts.push(usage);

  const status: ChatStatus = context.live
    ? "streaming"
    : snapshot.runs?.at(-1)?.status === "failed"
      ? "error"
      : "ready";
  const enabled = capabilityResolver([
    ...(snapshot.session?.capabilities ?? []),
    ...(options.capabilities ?? []),
  ]);

  return {
    messages,
    activity: activityParts(snapshot, context),
    status,
    input: { status, canAttach: enabled("files.upload") },
  };
}
