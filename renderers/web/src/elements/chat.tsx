import type {
  ChatData,
  ChatPartData,
  ChatStatus,
  MessageData,
  PromptInputData,
  SourceData,
  SuggestionData,
} from "@beyond-digital/aiux-protocol-types/elements";
import { PencilIcon, RotateCcwIcon, ThumbsDownIcon, ThumbsUpIcon } from "lucide-react";
import { useMemo, type ComponentProps, type ReactNode } from "react";
import {
  MessageScroller,
  MessageScrollerButton,
  MessageScrollerContent,
  MessageScrollerItem,
  MessageScrollerProvider,
  MessageScrollerViewport,
} from "../components/ui/message-scroller.js";
import { Trace, TraceLine, TraceTitle } from "../components/ui/trace.js";
import { cn } from "../lib/utils.js";
import { ChainOfThoughtView } from "./chain-of-thought.jsx";
import { CheckpointView } from "./checkpoint.jsx";
import { ConfirmationView } from "./confirmation.jsx";
import { ContextView } from "./context.jsx";
import { FileTreeView } from "./file-tree.jsx";
import { InlineCitationView } from "./inline-citation.jsx";
import {
  getMessagePresentation,
  Message,
  MessageAction,
  MessageActions,
  MessageAttachment,
  MessageAttachments,
  MessageAvatar,
  MessageBubble,
  MessageContent,
  MessageCopyAction,
  MessageError,
  MessageFooter,
  MessageHeader,
  MessageResponse,
  type MessagePresentation,
} from "./message.jsx";
import { PlanView } from "./plan.jsx";
import { PromptInputView } from "./prompt-input.jsx";
import { QueueView } from "./queue.jsx";
import { ReasoningView } from "./reasoning.jsx";
import { emit, type ElementEvent, type ElementViewProps } from "./shared.js";
import { SourcesView } from "./sources.jsx";
import { StackTraceView } from "./stack-trace.jsx";
import { SubagentView } from "./subagent.jsx";
import { SuggestionView } from "./suggestion.jsx";
import { TaskView } from "./task.jsx";
import { TerminalView } from "./terminal.jsx";
import { TestResultsView } from "./test-results.jsx";
import { ToolView } from "./tool.jsx";

export type ChatMessageData = ChatData["messages"][number];

type OnEvent = ((e: ElementEvent) => void) | undefined;

/** Parts that draw as trace lines. Neighbours share one trace column. */
const TRACE_PARTS: ReadonlySet<string> = new Set<ChatPartData["type"]>([
  "chain-of-thought",
  "confirmation",
  "plan",
  "queue",
  "reasoning",
  "sources",
  "stack-trace",
  "subagent",
  "task",
  "terminal",
  "test-results",
  "tool",
]);

/** The parts of a message. Plain `text` reads as one text part after any non-text parts. */
export function getChatMessageParts(message: ChatMessageData): ChatPartData[] {
  const parts = message.parts ?? [];
  if (!message.text || parts.some((part) => part.type === "text")) return parts;
  return [...parts, { type: "text", id: `${message.id}-text`, text: message.text }];
}

/**
 * False for parts that draw nothing in the message list: unknown types, empty content, and
 * suggestions, which sit above the input instead.
 */
export function isChatPartVisible(part: ChatPartData): boolean {
  switch (part.type) {
    case "text":
      return part.text !== "";
    case "reasoning":
      return part.text.trim() !== "" || part.streaming === true;
    case "sources":
      return part.sources.length > 0;
    case "inline-citation":
      return Boolean(part.text) || part.sources.length > 0;
    case "queue":
      return part.items.length > 0;
    case "file-tree":
      return part.entries.length > 0;
    case "chain-of-thought":
    case "checkpoint":
    case "confirmation":
    case "context":
    case "plan":
    case "stack-trace":
    case "subagent":
    case "task":
    case "terminal":
    case "test-results":
    case "tool":
      return true;
    default:
      return false;
  }
}

export type ChatPartGroup =
  | { kind: "trace"; parts: ChatPartData[] }
  | { kind: "part"; part: ChatPartData };

/** Visible parts in order, with consecutive trace-like parts gathered together. */
export function groupChatParts(
  parts: ChatPartData[],
  /** Parts the caller draws itself: always visible, never inside a trace. */
  isCustom?: (part: ChatPartData) => boolean,
): ChatPartGroup[] {
  const groups: ChatPartGroup[] = [];
  for (const part of parts) {
    const custom = isCustom?.(part) === true;
    if (!custom && !isChatPartVisible(part)) continue;
    if (custom || !TRACE_PARTS.has(part.type)) {
      groups.push({ kind: "part", part });
      continue;
    }
    const last = groups.at(-1);
    if (last?.kind === "trace") last.parts.push(part);
    else groups.push({ kind: "trace", parts: [part] });
  }
  return groups;
}

/** Targets for the `aiux-cite:<id>` links in a message's text. */
function citedSources(parts: ChatPartData[]): SourceData[] {
  return parts.flatMap((part) =>
    part.type === "sources" || part.type === "inline-citation" ? part.sources : [],
  );
}

export type ChatPresentation = {
  /** Set when there is nothing to show yet. */
  empty?: { title: string; description: string };
  /** Where the "Thinking" line goes: inside a message, or on a row of its own. */
  thinking?: { messageId?: string };
  /** The latest message's suggestions, shown above the input. */
  suggestions: SuggestionData["suggestions"];
  /** Suggestion id to the message part it came from, for its event. */
  suggestionTargets: Record<string, { messageId: string; partId: string }>;
  /** The composer's data. Its status falls back to the chat's. */
  input: PromptInputData;
};

export function getChatPresentation(
  data: ChatData,
  /** Whether a part draws something, for callers that add their own kinds. */
  isVisible: (part: ChatPartData) => boolean = isChatPartVisible,
): ChatPresentation {
  const { messages, status } = data;
  const busy = status === "submitted" || status === "streaming";
  const last = messages.at(-1);
  const inputStatus: ChatStatus | undefined = data.input?.status ?? status;
  const parts = last ? getChatMessageParts(last) : [];

  const suggested = parts.flatMap((part) => (part.type === "suggestion" ? [part] : []));

  const presentation: ChatPresentation = {
    suggestions: suggested.flatMap((part) => part.suggestions),
    suggestionTargets: Object.fromEntries(
      last
        ? suggested.flatMap((part) =>
            part.suggestions.map((s) => [s.id, { messageId: last.id, partId: part.id }]),
          )
        : [],
    ),
    input: { ...data.input, ...(inputStatus ? { status: inputStatus } : {}) },
  };

  if (!last || last.role === "user") {
    if (busy) presentation.thinking = {};
    else if (!last) {
      presentation.empty = {
        title: data.emptyTitle ?? "Start a conversation",
        description: data.emptyDescription ?? "Send a message to begin.",
      };
    }
  } else if (
    (busy || last.streaming === true) &&
    !last.errorText &&
    !parts.some(isVisible)
  ) {
    presentation.thinking = { messageId: last.id };
  }

  return presentation;
}

/** The chat column: conversation above, composer pinned below. Give it a height. */
export function Chat({ className, ...props }: ComponentProps<"div">) {
  return (
    <div
      data-slot="chat"
      className={cn("aie flex size-full min-h-0 min-w-0 flex-col bg-background", className)}
      {...props}
    />
  );
}

export type ChatConversationProps = ComponentProps<typeof MessageScrollerContent> & {
  /** Classes for the scroller frame. */
  scrollerClassName?: string | undefined;
  /** Roles and handlers for the scrolling element. */
  viewportProps?: ComponentProps<typeof MessageScrollerViewport> | undefined;
  /** Room left above a settled anchor row. */
  previousItemPeek?: number | undefined;
};

/**
 * The scrolling message list. Follows new content while the reader is at the end, settles a new
 * anchor row near the top, and offers "Scroll to end". Children are `ChatItem`s.
 */
export function ChatConversation({
  className,
  scrollerClassName,
  viewportProps,
  previousItemPeek = 64,
  children,
  ...props
}: ChatConversationProps) {
  return (
    <MessageScrollerProvider
      autoScroll
      defaultScrollPosition="last-anchor"
      scrollEdgeThreshold={8}
      scrollPreviousItemPeek={previousItemPeek}
    >
      <MessageScroller className={cn("flex-1", scrollerClassName)}>
        <MessageScrollerViewport {...viewportProps}>
          {/* Gutters and gap include the 4px each row pads itself with. */}
          <MessageScrollerContent
            className={cn("gap-4 px-3 py-3 sm:px-5 lg:px-7", className)}
            {...props}
          >
            {children}
          </MessageScrollerContent>
        </MessageScrollerViewport>
        <MessageScrollerButton />
      </MessageScroller>
    </MessageScrollerProvider>
  );
}

/** One row of the list. The padding keeps focus rings inside the row's paint containment. */
export function ChatItem({ className, ...props }: ComponentProps<typeof MessageScrollerItem>) {
  return <MessageScrollerItem className={cn("mx-auto w-full max-w-182 p-1", className)} {...props} />;
}

export type ChatEmptyProps = Omit<ComponentProps<"div">, "title"> & {
  title: ReactNode;
  description?: ReactNode | undefined;
};

export function ChatEmpty({ title, description, className, ...props }: ChatEmptyProps) {
  return (
    <div
      data-slot="chat-empty"
      className={cn(
        "flex min-h-0 flex-1 flex-col items-center justify-center gap-2 overflow-y-auto px-4 text-center sm:px-6 lg:px-8",
        className,
      )}
      {...props}
    >
      <h2 className="text-xl font-semibold text-balance wrap-anywhere">{title}</h2>
      {description ? (
        <p className="max-w-prose text-sm text-pretty wrap-anywhere text-muted-foreground">
          {description}
        </p>
      ) : null}
    </div>
  );
}

/** Shown while a reply has started and has nothing to show yet. */
export function ChatThinking({ className, ...props }: ComponentProps<"div">) {
  return (
    <div data-slot="chat-thinking" className={cn("flex min-w-0", className)} {...props}>
      <TraceLine status="running">
        <TraceTitle>Thinking</TraceTitle>
      </TraceLine>
    </div>
  );
}

export type ChatPartProps = {
  part: ChatPartData;
  /** How a text part sits: the user's muted bubble or the assistant's ghost one. */
  align?: MessagePresentation["align"] | undefined;
  variant?: MessagePresentation["variant"] | undefined;
  /** This text is still arriving. */
  streaming?: boolean | undefined;
  /** Targets of `aiux-cite:` links in a text part. */
  sources?: SourceData[] | undefined;
  /** Show a text part as written, unless the part's own `literal` flag says otherwise. */
  literal?: boolean | undefined;
  /** The message that holds the part. Its events then carry `messageId` and `partId`. */
  messageId?: string | undefined;
  onEvent?: OnEvent;
};

/** One part drawn by its element. Unknown types render nothing. */
export function ChatPart({
  part,
  align = "start",
  variant = "ghost",
  streaming,
  sources,
  literal,
  messageId,
  onEvent: hostEvent,
}: ChatPartProps) {
  const partId = part.id;
  const onEvent = useMemo<OnEvent>(() => {
    if (!hostEvent || messageId === undefined) return hostEvent;
    return ({ action, payload }) =>
      hostEvent({ action, payload: { ...payload, messageId, partId } });
  }, [hostEvent, messageId, partId]);

  switch (part.type) {
    case "text":
      return (
        <MessageBubble variant={variant} align={align}>
          <MessageResponse
            // Set by the protocol mapping; not part of the shared element contract.
            literal={(part as { literal?: boolean }).literal ?? literal}
            streaming={streaming}
            sources={sources}
            onEvent={onEvent}
          >
            {part.text}
          </MessageResponse>
        </MessageBubble>
      );
    case "chain-of-thought":
      return <ChainOfThoughtView data={part} onEvent={onEvent} />;
    case "checkpoint":
      return <CheckpointView data={part} onEvent={onEvent} />;
    case "confirmation":
      return <ConfirmationView data={part} onEvent={onEvent} />;
    case "context":
      return <ContextView data={part} onEvent={onEvent} />;
    case "file-tree":
      return <FileTreeView data={part} onEvent={onEvent} />;
    case "inline-citation":
      return <InlineCitationView data={part} onEvent={onEvent} />;
    case "plan":
      return <PlanView data={part} onEvent={onEvent} />;
    case "queue":
      return <QueueView data={part} onEvent={onEvent} />;
    case "reasoning":
      return <ReasoningView data={part} onEvent={onEvent} />;
    case "sources":
      return <SourcesView data={part} onEvent={onEvent} />;
    case "stack-trace":
      return <StackTraceView data={part} onEvent={onEvent} />;
    case "subagent":
      return <SubagentView data={part} onEvent={onEvent} />;
    case "suggestion":
      return <SuggestionView data={part} onEvent={onEvent} />;
    case "task":
      return <TaskView data={part} onEvent={onEvent} />;
    case "terminal":
      return <TerminalView data={part} onEvent={onEvent} />;
    case "test-results":
      return <TestResultsView data={part} onEvent={onEvent} />;
    case "tool":
      return <ToolView data={part} onEvent={onEvent} />;
    default:
      return null;
  }
}

export type ChatPartsProps = {
  parts: ChatPartData[];
  align?: MessagePresentation["align"] | undefined;
  variant?: MessagePresentation["variant"] | undefined;
  /** The message is still streaming: a trailing text part shows a caret. */
  streaming?: boolean | undefined;
  /** Draws a part in place of its element. Return `undefined` to keep the element. */
  renderPart?: ((part: ChatPartData) => ReactNode) | undefined;
  /** Show text parts as written: the tool, system and user roles. */
  literal?: boolean | undefined;
  /** Added with `partId` to every event a part raises. */
  messageId?: string | undefined;
  onEvent?: OnEvent;
};

// Keys follow the part, so the reader's open choices survive new parts arriving.
const partKey = (part: ChatPartData) => `${part.type}:${part.id}`;

/** A message body: text, element parts and shared trace columns, in order. */
export function ChatParts({
  parts,
  align,
  variant,
  streaming,
  renderPart,
  literal,
  messageId,
  onEvent,
}: ChatPartsProps) {
  const sources = citedSources(parts);
  const tail = parts.at(-1);
  const custom = new Map<ChatPartData, ReactNode>();
  for (const part of parts) {
    const node = renderPart?.(part);
    if (node !== undefined) custom.set(part, node);
  }

  return (
    <>
      {groupChatParts(parts, (part) => custom.has(part)).map((group) => {
        if (group.kind === "trace") {
          return (
            <Trace key={partKey(group.parts[0]!)}>
              {group.parts.map((part) => (
                <ChatPart
                  key={partKey(part)}
                  part={part}
                  messageId={messageId}
                  onEvent={onEvent}
                />
              ))}
            </Trace>
          );
        }
        const { part } = group;
        if (custom.has(part)) {
          return (
            <div key={partKey(part)} data-slot="chat-part" className="w-full min-w-0">
              {custom.get(part)}
            </div>
          );
        }
        if (part.type === "text") {
          return (
            <ChatPart
              key={partKey(part)}
              part={part}
              align={align}
              variant={variant}
              streaming={streaming === true && part === tail}
              sources={sources}
              literal={literal}
              messageId={messageId}
              onEvent={onEvent}
            />
          );
        }
        return (
          // The wrapper stops buttons from stretching across the column.
          <div key={partKey(part)} data-slot="chat-part" className="w-full min-w-0">
            <ChatPart part={part} messageId={messageId} onEvent={onEvent} />
          </div>
        );
      })}
    </>
  );
}

export type ChatMessageProps = {
  message: ChatMessageData;
  /** Shows the "Thinking" line in the body. */
  thinking?: boolean | undefined;
  /** Draws a part in place of its element. Return `undefined` to keep the element. */
  renderPart?: ChatPartsProps["renderPart"];
  onEvent?: OnEvent;
  className?: string | undefined;
};

/** One message and its parts. Footer and error events carry the message's id. */
export function ChatMessage({
  message,
  thinking = false,
  renderPart,
  onEvent,
  className,
}: ChatMessageProps) {
  const { id: messageId, attachments = [], feedback } = message;
  const parts = getChatMessageParts(message);
  const text = parts.flatMap((part) => (part.type === "text" ? [part.text] : [])).join("\n\n");
  const data: MessageData = { ...message, text };
  const { align, variant, actions } = getMessagePresentation(data);
  // The assistant has no bubble padding to line up with.
  const inset = align === "start" ? "px-0" : undefined;

  const action = (name: (typeof actions)[number]) => {
    switch (name) {
      case "copy":
        return (
          <MessageCopyAction
            key={name}
            value={text}
            onClick={() => emit(onEvent, "aiux.message.copy", { messageId })}
          />
        );
      case "retry":
        return (
          <MessageAction
            key={name}
            label="Retry response"
            onClick={() => emit(onEvent, "aiux.message.retry", { messageId })}
          >
            <RotateCcwIcon />
          </MessageAction>
        );
      case "good":
      case "bad":
        return (
          <MessageAction
            key={name}
            label={name === "good" ? "Good response" : "Bad response"}
            aria-pressed={feedback === name}
            onClick={() => emit(onEvent, "aiux.message.feedback", { messageId, value: name })}
          >
            {name === "good" ? <ThumbsUpIcon /> : <ThumbsDownIcon />}
          </MessageAction>
        );
      case "edit":
        return (
          <MessageAction
            key={name}
            label="Edit"
            onClick={() => emit(onEvent, "aiux.message.edit", { messageId })}
          >
            <PencilIcon />
          </MessageAction>
        );
      default:
        return null;
    }
  };

  return (
    <Message
      align={align}
      data-role={message.role}
      aria-busy={message.streaming === true || thinking || undefined}
      className={className}
    >
      {message.avatarUrl || message.avatarName ? (
        <MessageAvatar src={message.avatarUrl} name={message.avatarName} />
      ) : null}
      <MessageContent>
        {message.header ? <MessageHeader className={inset}>{message.header}</MessageHeader> : null}
        {attachments.length > 0 ? (
          <MessageAttachments>
            {attachments.map((attachment) => (
              <MessageAttachment
                key={attachment.id}
                attachment={attachment}
                onOpen={() =>
                  emit(onEvent, "aiux.attachment.open", { attachmentId: attachment.id })
                }
              />
            ))}
          </MessageAttachments>
        ) : null}
        <ChatParts
          parts={parts}
          align={align}
          variant={variant}
          streaming={message.streaming}
          renderPart={renderPart}
          literal={["user", "system", "tool"].includes(message.role)}
          messageId={messageId}
          onEvent={onEvent}
        />
        {thinking ? <ChatThinking /> : null}
        {message.errorText ? (
          <MessageError
            errorText={message.errorText}
            onRetry={() => emit(onEvent, "aiux.error.retry", { messageId })}
          />
        ) : null}
        {message.footer || actions.length > 0 ? (
          <MessageFooter className={cn("flex-wrap gap-2", inset)}>
            {message.footer ? (
              <span className="min-w-0 wrap-anywhere">{message.footer}</span>
            ) : null}
            {actions.length > 0 ? <MessageActions>{actions.map(action)}</MessageActions> : null}
          </MessageFooter>
        ) : null}
      </MessageContent>
    </Message>
  );
}

/** The area pinned under the conversation, in the same 720px column. */
export function ChatFooter({ className, children, ...props }: ComponentProps<"div">) {
  return (
    <div
      data-slot="chat-footer"
      className={cn("shrink-0 px-4 pt-2 pb-4 sm:px-6 lg:px-8", className)}
      {...props}
    >
      <div className="mx-auto flex w-full max-w-180 min-w-0 flex-col gap-2">{children}</div>
    </div>
  );
}

/** A message with nothing to draw gets no row, so it leaves no gap. */
function hasRow(message: ChatMessageData): boolean {
  return Boolean(
    getChatMessageParts(message).some(isChatPartVisible) ||
      message.attachments?.length ||
      message.actions?.length ||
      message.errorText ||
      message.header ||
      message.footer,
  );
}

export type ChatViewProps = ElementViewProps<ChatData> & {
  /** Receives pasted and dropped files while `data.input.canAttach` is true. */
  onFiles?: ((files: File[]) => void) | undefined;
};

/** A whole chat drawn from data: messages, suggestions and the composer. */
export function ChatView({ data, onEvent, onFiles, className }: ChatViewProps) {
  const { empty, thinking, suggestions, suggestionTargets, input } = getChatPresentation(data);

  return (
    <Chat className={className}>
      {empty ? (
        <ChatEmpty title={empty.title} description={empty.description} />
      ) : (
        <ChatConversation>
          {data.messages.map((message) => {
            const waiting = thinking?.messageId === message.id;
            if (!waiting && !hasRow(message)) return null;
            return (
              <ChatItem
                key={message.id}
                messageId={message.id}
                scrollAnchor={message.role === "user"}
              >
                <ChatMessage message={message} thinking={waiting} onEvent={onEvent} />
              </ChatItem>
            );
          })}
          {thinking && thinking.messageId === undefined ? (
            <ChatItem key="aiux-thinking">
              <ChatThinking />
            </ChatItem>
          ) : null}
        </ChatConversation>
      )}
      <ChatFooter>
        <SuggestionView
          data={{ suggestions }}
          onEvent={
            onEvent &&
            (({ action, payload }) =>
              onEvent({
                action,
                payload: { ...payload, ...suggestionTargets[String(payload.suggestionId)] },
              }))
          }
        />
        <PromptInputView data={input} onEvent={onEvent} onFiles={onFiles} />
      </ChatFooter>
    </Chat>
  );
}
