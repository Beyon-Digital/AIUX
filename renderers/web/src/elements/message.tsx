import type {
  AttachmentData,
  MessageData,
  SourceData,
} from "@beyond-digital/aiux-protocol-types/elements";
import {
  CheckIcon,
  CircleAlertIcon,
  CopyIcon,
  FileIcon,
  ImageIcon,
  PencilIcon,
  RotateCcwIcon,
  ThumbsDownIcon,
  ThumbsUpIcon,
  XIcon,
} from "lucide-react";
import { useEffect, useState, type ComponentProps } from "react";
import {
  Attachment,
  AttachmentAction,
  AttachmentActions,
  AttachmentContent,
  AttachmentDescription,
  AttachmentGroup,
  AttachmentMedia,
  AttachmentTitle,
  AttachmentTrigger,
} from "../components/ui/attachment.js";
import { Bubble, BubbleContent } from "../components/ui/bubble.js";
import { Button } from "../components/ui/button.js";
import {
  Message as MessagePrimitive,
  MessageAvatar as MessageAvatarPrimitive,
  MessageContent,
  MessageFooter,
  MessageHeader,
} from "../components/ui/message.js";
import { useCopyToClipboard } from "../hooks.js";
import { cn } from "../lib/utils.js";
import {
  InlineCitationCard,
  InlineCitationContent,
  InlineCitationSource,
  InlineCitationTrigger,
} from "./inline-citation.jsx";
import { Response, type CitationRenderProps, type ResponseProps } from "./markdown.jsx";
import { emit, type ElementViewProps } from "./shared.js";

export { MessageContent, MessageFooter, MessageHeader };

type MessageActionName = NonNullable<MessageData["actions"]>[number];

export type MessagePresentation = {
  align: "start" | "end";
  variant: "muted" | "ghost";
  /** Known footer actions, in order, without repeats. */
  actions: MessageActionName[];
  /** False when there is no text and none is on its way. */
  bubble: boolean;
};

const ACTIONS: readonly string[] = ["copy", "retry", "good", "bad", "edit"];

/** Alignment, bubble style and footer actions. Unknown roles read as assistant. */
export function getMessagePresentation(data: MessageData): MessagePresentation {
  const user = data.role === "user";
  return {
    align: user ? "end" : "start",
    variant: user ? "muted" : "ghost",
    actions: [...new Set(data.actions ?? [])].filter((a) => ACTIONS.includes(a)),
    bubble: data.text !== "" || data.streaming === true,
  };
}

function formatBytes(bytes: number): string {
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${Math.round(bytes / 1024)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

/** The line under an attachment's name: progress, failure reason or size. */
export function getAttachmentDescription(attachment: AttachmentData): string | undefined {
  const { state, progress, errorText, sizeBytes, mediaType } = attachment;
  switch (state) {
    case "uploading": {
      if (progress === undefined) return "Uploading";
      return `Uploading ${Math.round(Math.min(1, Math.max(0, progress)) * 100)}%`;
    }
    case "processing":
      return "Processing";
    case "error":
      return errorText || "Upload failed";
    // done, idle, absent and unknown states.
    default:
      return sizeBytes === undefined ? mediaType : formatBytes(sizeBytes);
  }
}

export function Message({ className, ...props }: ComponentProps<typeof MessagePrimitive>) {
  return <MessagePrimitive className={cn("aie", className)} {...props} />;
}

export type MessageAvatarProps = Omit<ComponentProps<"div">, "children"> & {
  src?: string | undefined;
  name?: string | undefined;
};

/** A 32px picture, or the first letter of the name. */
export function MessageAvatar({ src, name, className, ...props }: MessageAvatarProps) {
  const initial = Array.from(name?.trim() ?? "")[0]?.toUpperCase();
  return (
    <MessageAvatarPrimitive className={cn("size-8", className)} {...props}>
      {src ? (
        <img src={src} alt={name ?? ""} className="size-full object-cover" />
      ) : (
        <span
          {...(name ? { role: "img", "aria-label": name } : { "aria-hidden": true })}
          className="text-xs font-medium text-muted-foreground"
        >
          {initial}
        </span>
      )}
    </MessageAvatarPrimitive>
  );
}

/**
 * A row of attachment tiles that scrolls sideways. In an `align="end"` message
 * the row and its tiles sit at the end; an auto margin keeps overflow reachable.
 */
export function MessageAttachments({
  className,
  ...props
}: ComponentProps<typeof AttachmentGroup>) {
  return (
    <AttachmentGroup
      role="list"
      aria-label="Attachments"
      className={cn(
        "max-w-full group-data-[align=end]/message:self-end group-data-[align=end]/message:*:first:ms-auto",
        className,
      )}
      {...props}
    />
  );
}

export type MessageAttachmentProps = Omit<
  ComponentProps<typeof Attachment>,
  "children" | "state"
> & {
  attachment: AttachmentData;
  /** Makes the tile a button. */
  onOpen?: (() => void) | undefined;
  /** Adds a remove button. */
  onRemove?: (() => void) | undefined;
  disabled?: boolean | undefined;
};

export function MessageAttachment({
  attachment,
  onOpen,
  onRemove,
  disabled = false,
  className,
  ...props
}: MessageAttachmentProps) {
  const { name, mediaType, url, state } = attachment;
  const failed = state === "error";
  const isImage = mediaType?.startsWith("image/") ?? false;
  const preview = isImage && url && !failed ? url : undefined;
  const Icon = failed ? CircleAlertIcon : isImage ? ImageIcon : FileIcon;
  const description = getAttachmentDescription(attachment);

  return (
    <Attachment
      role="listitem"
      size="sm"
      state={state ?? "done"}
      className={cn("max-w-64", className)}
      {...props}
    >
      <AttachmentMedia variant={preview ? "image" : "icon"} aria-hidden="true">
        {preview ? <img src={preview} alt="" /> : <Icon />}
      </AttachmentMedia>
      <AttachmentContent>
        <AttachmentTitle>{name}</AttachmentTitle>
        {description ? (
          <AttachmentDescription
            className={cn("tabular-nums", failed && "whitespace-normal wrap-anywhere text-destructive")}
          >
            {description}
          </AttachmentDescription>
        ) : null}
      </AttachmentContent>
      {onRemove ? (
        <AttachmentActions>
          <AttachmentAction
            type="button"
            aria-label={`Remove ${name}`}
            disabled={disabled}
            onClick={onRemove}
          >
            <XIcon />
          </AttachmentAction>
        </AttachmentActions>
      ) : null}
      {onOpen ? <AttachmentTrigger aria-label={`Open ${name}`} onClick={onOpen} /> : null}
    </Attachment>
  );
}

export type MessageBubbleProps = ComponentProps<typeof Bubble>;

/** The surface around the text. `ghost` spans the full width without padding. */
export function MessageBubble({ variant = "ghost", className, children, ...props }: MessageBubbleProps) {
  const ghost = variant === "ghost";
  return (
    <Bubble variant={variant} className={cn(ghost && "w-full", className)} {...props}>
      <BubbleContent className={cn(ghost && "w-full overflow-visible")}>{children}</BubbleContent>
    </Bubble>
  );
}

/** An `aiux-cite:` link as a citation button with its source in a popover. */
function renderMessageCitation({ source, children, onOpen }: CitationRenderProps) {
  return (
    <InlineCitationCard>
      <InlineCitationTrigger>
        <span className="sr-only">Source: </span>
        <span className="truncate">{children}</span>
      </InlineCitationTrigger>
      <InlineCitationContent>
        <InlineCitationSource source={source} onOpen={onOpen} />
      </InlineCitationContent>
    </InlineCitationCard>
  );
}

/** Markdown whose citations open as popovers. */
export function MessageResponse({
  renderCitation = renderMessageCitation,
  ...props
}: ResponseProps) {
  return <Response renderCitation={renderCitation} {...props} />;
}

export type MessageErrorProps = Omit<ComponentProps<"div">, "children"> & {
  errorText: string;
  onRetry?: (() => void) | undefined;
};

export function MessageError({ errorText, onRetry, className, ...props }: MessageErrorProps) {
  return (
    <div
      data-slot="message-error"
      className={cn("flex max-w-full flex-wrap items-center gap-2 text-sm text-destructive", className)}
      {...props}
    >
      <CircleAlertIcon aria-hidden="true" className="size-4 shrink-0" />
      <span role="alert" className="min-w-0 wrap-anywhere">
        {errorText}
      </span>
      {onRetry ? (
        <Button type="button" variant="outline" size="sm" onClick={onRetry}>
          Retry
        </Button>
      ) : null}
    </div>
  );
}

export function MessageActions({ className, ...props }: ComponentProps<"div">) {
  return (
    <div
      data-slot="message-actions"
      className={cn("flex flex-wrap items-center gap-1", className)}
      {...props}
    />
  );
}

export type MessageActionProps = Omit<ComponentProps<typeof Button>, "aria-label"> & {
  /** Names the icon-only button. */
  label: string;
};

export function MessageAction({ label, className, ...props }: MessageActionProps) {
  return (
    <Button
      type="button"
      variant="ghost"
      size="icon-sm"
      data-slot="message-action"
      aria-label={label}
      title={label}
      className={cn("aria-pressed:bg-muted aria-pressed:text-foreground aria-pressed:[&_svg]:fill-current", className)}
      {...props}
    />
  );
}

export type MessageCopyActionProps = Omit<MessageActionProps, "label" | "children"> & {
  /** Written to the clipboard. */
  value: string;
};

/** Copies `value` and shows a check for two seconds. */
export function MessageCopyAction({ value, onClick, ...props }: MessageCopyActionProps) {
  const { copy } = useCopyToClipboard();
  // Counts presses so that each one restarts the two seconds.
  const [press, setPress] = useState(0);

  useEffect(() => {
    if (press === 0) return;
    const timeout = setTimeout(() => setPress(0), 2000);
    return () => clearTimeout(timeout);
  }, [press]);

  const copied = press > 0;

  return (
    <>
      <MessageAction
        label={copied ? "Copied" : "Copy"}
        onClick={(event) => {
          onClick?.(event);
          copy(value);
          setPress((n) => n + 1);
        }}
        {...props}
      >
        {copied ? <CheckIcon /> : <CopyIcon />}
      </MessageAction>
      <span aria-live="polite" className="sr-only">
        {copied ? "Copied" : ""}
      </span>
    </>
  );
}

export type MessageViewProps = ElementViewProps<MessageData> & {
  /** Targets of `aiux-cite:<id>` links in the text. */
  sources?: SourceData[] | undefined;
};

/** A chat message drawn from data. */
export function MessageView({ data, sources, onEvent, className }: MessageViewProps) {
  const { align, variant, actions, bubble } = getMessagePresentation(data);
  const { id: messageId, attachments = [], feedback } = data;

  const action = (name: MessageActionName) => {
    switch (name) {
      case "copy":
        return (
          <MessageCopyAction
            key={name}
            value={data.text}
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

  // Keyed so the copied state never carries over to another message.
  return (
    <Message
      key={messageId}
      align={align}
      data-role={data.role}
      aria-busy={data.streaming === true || undefined}
      className={className}
    >
      {data.avatarUrl || data.avatarName ? (
        <MessageAvatar src={data.avatarUrl} name={data.avatarName} />
      ) : null}
      <MessageContent>
        {data.header ? <MessageHeader>{data.header}</MessageHeader> : null}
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
        {bubble ? (
          <MessageBubble variant={variant} align={align}>
            <MessageResponse
              literal={["user", "system", "tool"].includes(data.role)}
              streaming={data.streaming}
              sources={sources}
              onEvent={onEvent}
            >
              {data.text}
            </MessageResponse>
          </MessageBubble>
        ) : null}
        {data.errorText ? (
          <MessageError
            errorText={data.errorText}
            onRetry={() => emit(onEvent, "aiux.error.retry", { messageId })}
          />
        ) : null}
        {data.footer || actions.length > 0 ? (
          <MessageFooter className="flex-wrap gap-2">
            {data.footer ? <span className="min-w-0 wrap-anywhere">{data.footer}</span> : null}
            {actions.length > 0 ? <MessageActions>{actions.map(action)}</MessageActions> : null}
          </MessageFooter>
        ) : null}
      </MessageContent>
    </Message>
  );
}
