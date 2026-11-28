import type {
  ChatPartData,
  ElementEvent,
} from "@beyond-digital/aiux-protocol-types/elements";
import { forwardRef, useCallback, useMemo, type ReactNode } from "react";
import { useAiuxRenderContext } from "./context.js";
import {
  ChatMessage,
  ChatPart,
  type ChatMessageData,
} from "./elements/chat.jsx";
import {
  createMappingContext,
  isPassthroughPart,
  toChatMessage,
  type AiuxChatMessageData,
  type AiuxChatPartData,
} from "./mapping.js";
import { PartView } from "./parts.jsx";
import type { Message } from "./types.js";

const ROLE_LABEL: Record<Message["role"], string> = {
  user: "You",
  assistant: "Assistant",
  system: "System",
  tool: "Tool",
};

/** The element event sink for `onAction`; absent when there is no host. */
export function useElementEvents():
  | ((event: ElementEvent) => void)
  | undefined {
  const { onAction } = useAiuxRenderContext();
  const forward = useCallback(
    ({ action, payload }: ElementEvent) =>
      onAction?.({ id: action, payload }),
    [onAction],
  );
  return onAction ? forward : undefined;
}

function awaitsApproval(part: ChatPartData): boolean {
  return (
    (part.type === "tool" || part.type === "confirmation") &&
    part.state === "approval-requested"
  );
}

/** Draws what the elements cannot: passthrough parts and unanswerable approvals. */
export function usePartRenderer(
  messageId: string,
): (part: AiuxChatPartData) => ReactNode {
  const { onAction } = useAiuxRenderContext();
  return (part) => {
    if (isPassthroughPart(part)) {
      return <PartView part={part.part} messageId={messageId} />;
    }
    // Without a host the decision cannot be delivered, so it cannot be made.
    if (!onAction && awaitsApproval(part)) {
      return (
        <fieldset disabled className="contents">
          <ChatPart part={part} />
        </fieldset>
      );
    }
    return undefined;
  };
}

export interface AIMessageProps {
  message: Message;
  /** The mapped message, when the caller already has it from `toChatData`. */
  data?: AiuxChatMessageData | undefined;
  /** Show the "Thinking" line. */
  thinking?: boolean | undefined;
}

/**
 * One conversation message — an ARIA `article` inside the feed, drawn by the
 * message and part elements. Articles are focus targets for the feed's keyboard
 * navigation (focusable but not in the Tab order).
 */
export const AIMessage = forwardRef<HTMLElement, AIMessageProps>(
  function AIMessage({ message, data, thinking = false }, ref) {
    const { entities } = useAiuxRenderContext();
    const onEvent = useElementEvents();
    const renderPart = usePartRenderer(message.id);
    const mapped = useMemo(
      () =>
        data ??
        toChatMessage(
          message,
          createMappingContext({
            messages: [message],
            tools: [...entities.tools.values()],
            approvals: [...entities.approvals.values()],
          }),
        ),
      [data, message, entities],
    );
    const label = `${ROLE_LABEL[message.role]} message${
      message.status ? `, ${message.status}` : ""
    }`;
    return (
      <article
        ref={ref}
        role="article"
        aria-label={label}
        tabIndex={-1}
        className={`aiux-msg aiux-msg--${message.role}${
          message.status ? ` aiux-msg--${message.status}` : ""
        }`}
        data-aiux-message={message.id}
      >
        <ChatMessage
          // Passthrough parts are handled by `renderPart`.
          message={mapped as ChatMessageData}
          thinking={thinking}
          renderPart={renderPart}
          onEvent={onEvent}
        />
      </article>
    );
  },
);
