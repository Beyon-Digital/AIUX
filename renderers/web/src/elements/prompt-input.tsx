import type {
  AttachmentData,
  ChatStatus,
  PromptInputData,
} from "@beyond-digital/aiux-protocol-types/elements";
import { ArrowUpIcon, PlusIcon, SquareIcon } from "lucide-react";
import {
  createContext,
  useContext,
  useRef,
  useState,
  type ComponentProps,
  type RefObject,
} from "react";
import {
  InputGroup,
  InputGroupAddon,
  InputGroupButton,
  InputGroupTextarea,
} from "../components/ui/input-group.js";
import { Spinner } from "../components/ui/spinner.js";
import { useFileDrop } from "../hooks.js";
import { cn } from "../lib/utils.js";
import { MessageAttachment, MessageAttachments } from "./message.jsx";
import { ModelSelectorView } from "./model-selector.jsx";
import { emit, type ElementEvent, type ElementViewProps } from "./shared.js";

export type PromptInputPresentation = {
  placeholder: string;
  /** What the trailing button does. `error` and unknown states can send. */
  submit: "send" | "sending" | "stop";
};

export function getPromptInputPresentation(
  data: Pick<PromptInputData, "placeholder" | "status">,
): PromptInputPresentation {
  const placeholder = data.placeholder ?? "Send a message";
  switch (data.status) {
    case "submitted":
      return { placeholder, submit: "sending" };
    case "streaming":
      return { placeholder, submit: "stop" };
    default:
      return { placeholder, submit: "send" };
  }
}

type PromptInputContextValue = {
  text: string;
  setText: (text: string) => void;
  submit: PromptInputPresentation["submit"];
  disabled: boolean;
  canSend: boolean;
  send: () => void;
  onEvent: ((e: ElementEvent) => void) | undefined;
  onFiles: ((files: File[]) => void) | undefined;
  textarea: RefObject<HTMLTextAreaElement | null>;
};

const PromptInputContext = createContext<PromptInputContextValue | null>(null);

function usePromptInput(): PromptInputContextValue {
  const context = useContext(PromptInputContext);
  if (!context) throw new Error("PromptInput parts must be inside <PromptInput>");
  return context;
}

export type PromptInputProps = Omit<ComponentProps<"form">, "onSubmit"> & {
  /** Initial text. A later change from the host replaces the draft. */
  value?: string | undefined;
  status?: ChatStatus | undefined;
  disabled?: boolean | undefined;
  /** Sent with the text. Any attachment makes an empty draft sendable. */
  attachmentIds?: string[] | undefined;
  modelId?: string | undefined;
  effortId?: string | undefined;
  onEvent?: ((e: ElementEvent) => void) | undefined;
  /** Receives pasted and dropped files. Without it the browser handles both. */
  onFiles?: ((files: File[]) => void) | undefined;
};

const ignore = () => {};

/** The composer: owns the draft and sends it. */
export function PromptInput({
  value,
  status,
  disabled = false,
  attachmentIds = [],
  modelId,
  effortId,
  onEvent,
  onFiles,
  className,
  children,
  ...props
}: PromptInputProps) {
  const [draft, setDraft] = useState({ host: value, text: value ?? "" });
  if (draft.host !== value) setDraft({ host: value, text: value ?? draft.text });

  const textarea = useRef<HTMLTextAreaElement>(null);
  const { submit } = getPromptInputPresentation(status ? { status } : {});
  const canSend =
    !disabled && submit === "send" && (draft.text.trim() !== "" || attachmentIds.length > 0);
  const accept = disabled ? undefined : onFiles;
  // The hook tracks the drag; the files themselves are read in `onDrop` below.
  const drop = useFileDrop(ignore, accept !== undefined);

  const setText = (text: string) => {
    setDraft((previous) => ({ ...previous, text }));
    emit(onEvent, "aiux.composer.change", { text });
  };

  const send = () => {
    if (!canSend) return;
    emit(onEvent, "aiux.composer.send", {
      text: draft.text.trim(),
      attachmentIds,
      ...(modelId === undefined ? {} : { modelId }),
      ...(effortId === undefined ? {} : { effortId }),
    });
    setDraft((previous) => ({ ...previous, text: "" }));
    textarea.current?.focus();
  };

  return (
    <PromptInputContext.Provider
      value={{
        text: draft.text,
        setText,
        submit,
        disabled,
        canSend,
        send,
        onEvent,
        onFiles: accept,
        textarea,
      }}
    >
      <form
        data-slot="prompt-input"
        aria-label="Message composer"
        className={cn("aie w-full min-w-0", className)}
        {...props}
        onSubmit={(event) => {
          event.preventDefault();
          send();
        }}
      >
        <InputGroup
          data-dragging={drop.active || undefined}
          // A disabled button must not dim the whole composer.
          className={cn(
            "h-auto flex-col has-disabled:bg-transparent has-disabled:opacity-100 dark:has-disabled:bg-input/30",
            "data-dragging:border-dashed data-dragging:border-ring",
          )}
          {...drop.props}
          onDrop={(event) => {
            const files = Array.from(event.dataTransfer.files);
            drop.props.onDrop(event);
            if (files.length > 0) accept?.(files);
          }}
        >
          {children}
        </InputGroup>
      </form>
    </PromptInputContext.Provider>
  );
}

/** Attachment tiles above the text. */
export function PromptInputAttachments({
  className,
  children,
  ...props
}: ComponentProps<typeof MessageAttachments>) {
  return (
    <InputGroupAddon align="block-start" className="cursor-default">
      <MessageAttachments className={cn("w-full", className)} {...props}>
        {children}
      </MessageAttachments>
    </InputGroupAddon>
  );
}

/** One attachment with a remove button. */
export function PromptInputAttachment({
  attachment,
  ...props
}: Omit<ComponentProps<typeof MessageAttachment>, "onRemove" | "attachment"> & {
  attachment: AttachmentData;
}) {
  const { disabled, onEvent, textarea } = usePromptInput();
  return (
    <MessageAttachment
      attachment={attachment}
      disabled={disabled}
      onRemove={() => {
        emit(onEvent, "aiux.composer.attachment.remove", { attachmentId: attachment.id });
        // The button is about to disappear; keep focus in the composer.
        textarea.current?.focus();
      }}
      {...props}
    />
  );
}

/** Software keyboards use return for a new line. */
function hasTouchKeyboard(): boolean {
  return window.matchMedia?.("(pointer: coarse)").matches ?? false;
}

export type PromptInputTextareaProps = Omit<
  ComponentProps<typeof InputGroupTextarea>,
  "value" | "defaultValue"
>;

/** Grows to six lines. Enter sends, Shift+Enter breaks the line, Escape clears. */
export function PromptInputTextarea({
  className,
  onChange,
  onKeyDown,
  onPaste,
  ...props
}: PromptInputTextareaProps) {
  const { text, setText, disabled, send, onFiles, textarea } = usePromptInput();

  return (
    <InputGroupTextarea
      ref={textarea}
      aria-label="Message"
      placeholder="Send a message"
      rows={1}
      disabled={disabled}
      className={cn("max-h-[calc(6lh+1rem)] min-h-10 w-full px-3", className)}
      {...props}
      value={text}
      onChange={(event) => {
        onChange?.(event);
        setText(event.target.value);
      }}
      onKeyDown={(event) => {
        onKeyDown?.(event);
        // keyCode 229: Safari reports the key that ends a composition this way.
        if (event.defaultPrevented || event.nativeEvent.isComposing || event.keyCode === 229) {
          return;
        }
        if (event.key === "Enter" && !event.shiftKey && !hasTouchKeyboard()) {
          event.preventDefault();
          send();
        } else if (event.key === "Escape" && text) {
          event.preventDefault();
          setText("");
        }
      }}
      onPaste={(event) => {
        onPaste?.(event);
        const files = Array.from(event.clipboardData.files ?? []);
        if (event.defaultPrevented || !onFiles || files.length === 0) return;
        event.preventDefault();
        onFiles(files);
      }}
    />
  );
}

/** The bar under the text: attach, model selector, send. */
export function PromptInputFooter({
  className,
  ...props
}: Omit<ComponentProps<typeof InputGroupAddon>, "align">) {
  return (
    <InputGroupAddon
      align="block-end"
      className={cn("min-w-0 cursor-default flex-wrap", className)}
      {...props}
    />
  );
}

/** Asks the host to attach files (`aiux.composer.attach`). */
export function PromptInputAttachButton({
  onClick,
  ...props
}: ComponentProps<typeof InputGroupButton>) {
  const { disabled, onEvent } = usePromptInput();
  return (
    <InputGroupButton
      variant="outline"
      size="icon-sm"
      aria-label="Attach files"
      disabled={disabled}
      onClick={(event) => {
        onClick?.(event);
        emit(onEvent, "aiux.composer.attach");
      }}
      {...props}
    >
      <PlusIcon />
    </InputGroupButton>
  );
}

/** Send, a spinner while submitted, or Stop while streaming. */
export function PromptInputSubmit({
  className,
  ...props
}: Omit<ComponentProps<typeof InputGroupButton>, "type" | "children">) {
  const { submit, canSend, onEvent } = usePromptInput();
  const shared = { variant: "default", size: "icon-sm" } as const;
  const classes = cn("ms-auto", className);

  // Separate keys: a reused button would turn into `submit` during the Stop click.
  switch (submit) {
    case "sending":
      return (
        <InputGroupButton
          key="sending"
          {...shared}
          aria-label="Sending"
          className={classes}
          {...props}
          disabled
        >
          <Spinner aria-hidden="true" />
        </InputGroupButton>
      );
    case "stop":
      return (
        <InputGroupButton
          key="stop"
          {...shared}
          aria-label="Stop"
          className={classes}
          {...props}
          onClick={(event) => {
            props.onClick?.(event);
            emit(onEvent, "aiux.composer.cancel");
          }}
        >
          <SquareIcon className="fill-current" />
        </InputGroupButton>
      );
    default:
      return (
        <InputGroupButton
          key="send"
          {...shared}
          type="submit"
          aria-label="Send"
          className={classes}
          {...props}
          disabled={!canSend || props.disabled}
        >
          <ArrowUpIcon />
        </InputGroupButton>
      );
  }
}

export type PromptInputViewProps = ElementViewProps<PromptInputData> & {
  /** Receives pasted and dropped files while `data.canAttach` is true. */
  onFiles?: ((files: File[]) => void) | undefined;
};

/** The composer drawn from data. */
export function PromptInputView({ data, onEvent, onFiles, className }: PromptInputViewProps) {
  const { placeholder } = getPromptInputPresentation(data);
  const attachments = data.attachments ?? [];
  const disabled = data.disabled ?? false;

  return (
    <PromptInput
      value={data.value}
      status={data.status}
      disabled={disabled}
      attachmentIds={attachments.map((a) => a.id)}
      modelId={data.modelSelector?.selectedModelId}
      effortId={data.modelSelector?.selectedEffortId}
      onEvent={onEvent}
      onFiles={data.canAttach ? onFiles : undefined}
      className={className}
    >
      {attachments.length > 0 ? (
        <PromptInputAttachments>
          {attachments.map((attachment) => (
            <PromptInputAttachment key={attachment.id} attachment={attachment} />
          ))}
        </PromptInputAttachments>
      ) : null}
      <PromptInputTextarea placeholder={placeholder} />
      <PromptInputFooter>
        {data.canAttach ? <PromptInputAttachButton /> : null}
        {data.modelSelector ? (
          <ModelSelectorView data={data.modelSelector} onEvent={onEvent} disabled={disabled} />
        ) : null}
        <PromptInputSubmit />
      </PromptInputFooter>
    </PromptInput>
  );
}
