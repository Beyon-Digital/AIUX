import type { AiuxChatData, AiuxChatMessageData } from "./mapping.js";

type ActionName = NonNullable<AiuxChatMessageData["actions"]>[number];

/**
 * The footer actions a host offers under messages. A conversation shows none
 * unless the host asks. Only messages with words that have finished arriving get
 * them; each press reports an `aiux.message.*` action.
 */
export interface AiuxMessageActions {
  assistant?: ActionName[] | undefined;
  /** Used instead of `assistant` on the last assistant message. */
  latestAssistant?: ActionName[] | undefined;
  user?: ActionName[] | undefined;
  /** Used instead of `user` on the last user message. */
  latestUser?: ActionName[] | undefined;
  /** What the reader already thought of a message, by message id. */
  feedback?: Readonly<Record<string, "good" | "bad">> | undefined;
}

export function offerMessageActions(data: AiuxChatData, offer: AiuxMessageActions | undefined): AiuxChatData {
  if (!offer) return data;
  const messages = data.messages;
  const last = (role: "assistant" | "user"): number =>
    messages.reduce((found, message, index) => (message.role === role ? index : found), -1);
  const lastAssistant = last("assistant");
  const lastUser = last("user");
  return {
    ...data,
    messages: messages.map((message, index) => {
      const offered =
        message.role === "assistant"
          ? (index === lastAssistant ? offer.latestAssistant : undefined) ?? offer.assistant
          : message.role === "user"
            ? (index === lastUser ? offer.latestUser : undefined) ?? offer.user
            : undefined;
      const hasWords = (message.parts ?? []).some((part) => part.type === "text" && part.text !== "");
      if (!offered?.length || !hasWords || message.streaming === true) return message;
      const thought = offer.feedback?.[message.id];
      return { ...message, actions: offered, ...(thought ? { feedback: thought } : {}) };
    }),
  };
}
