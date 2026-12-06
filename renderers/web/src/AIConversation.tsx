import type {
  ChatData,
  ChatPartData,
} from "@beyond-digital/aiux-protocol-types/elements";
import {
  useCallback,
  useEffect,
  useMemo,
  useState,
  type CSSProperties,
  type JSX,
  type KeyboardEvent,
} from "react";
import { AIComposer } from "./AIComposer.jsx";
import { AIContextBar } from "./AIContextBar.jsx";
import { offerMessageActions, type AiuxMessageActions } from "./messageActions.js";
import { AIMessage, useElementEvents, usePartRenderer } from "./AIMessage.jsx";
import {
  AiuxRenderContext,
  buildEntityIndex,
  capabilityResolver,
  useAiuxRenderContext,
  type AiuxActionHandler,
  type AiuxCustomNodeComponent,
} from "./context.js";
import {
  Chat,
  ChatConversation,
  ChatEmpty,
  ChatFooter,
  ChatItem,
  ChatParts,
  ChatThinking,
  getChatPresentation,
  isChatPartVisible,
} from "./elements/chat.jsx";
import { SuggestionView } from "./elements/suggestion.jsx";
import { useFileDrop, useSessionSnapshot } from "./hooks.js";
import { PortalContainerContext } from "./lib/portal.js";
import {
  isPassthroughPart,
  toChatData,
  type AiuxChatData,
  type AiuxChatMessageData,
} from "./mapping.js";
import { useAiuxSession } from "./session.jsx";
import {
  resolveTheme,
  themeCssVars,
  themeShadcnVars,
  type AiuxTheme,
} from "./theme.js";
import {
  AIUX_ACTIONS,
  type AiuxSessionLike,
  type AiuxSnapshot,
  type Capability,
  type ContextEntity,
} from "./types.js";

export type AIConversationMode = "fullscreen" | "embedded";

export interface AIConversationProps {
  /** Live session object (from `@beyond-digital/aiux-core`). */
  session?: AiuxSessionLike | undefined;
  /** Or a session id resolved via `AiuxSessionProvider`. */
  sessionId?: string | undefined;
  /** Theme overrides — roles map to CSS custom properties (plan §7). */
  theme?: AiuxTheme | undefined;
  /** Extra context entities merged into the context bar. */
  context?: readonly ContextEntity[] | undefined;
  /** Capability declarations gating affordances (undeclared = enabled). */
  capabilities?: readonly Capability[] | undefined;
  /** Host action sink — every interaction emits a semantic action. */
  onAction?: AiuxActionHandler | undefined;
  /** Host registry for `custom` surface nodes (ADR 0007). */
  customNodes?: Readonly<Record<string, AiuxCustomNodeComponent>> | undefined;
  /** Presentation mode (plan §14): `fullscreen` fills its container. */
  mode?: AIConversationMode | undefined;
  /** What the empty composer says. */
  composerPlaceholder?: string | undefined;
  /** Text this session's composer starts with. See `AIComposer.defaultDraft`. */
  defaultDraft?: string | undefined;
  /** Show the title bar (default true). Turn it off under a host header. */
  showHeader?: boolean | undefined;
  /** Footer actions offered under messages (none by default). */
  messageActions?: AiuxMessageActions | undefined;
  /**
   * How far the host's own chrome covers the top of the conversation, in CSS
   * pixels: messages scroll under it and can be scrolled clear below it.
   */
  topInset?: number | undefined;
  /** The same for the bottom edge, for example under a floating composer. */
  bottomInset?: number | undefined;
}

const sessionKeys = new WeakMap<object, number>();
let lastSessionKey = 0;

/** A stable key per session object, so another session starts with fresh view state. */
function sessionKey(session: object): number {
  let key = sessionKeys.get(session);
  if (key === undefined) {
    key = ++lastSessionKey;
    sessionKeys.set(session, key);
  }
  return key;
}

const ARTICLE_SELECTOR = ".aiux-msg";

/** Where a new turn settles below the top of what the reader can see. */
const ANCHOR_PEEK = 64;

/** A usable inset: undefined stays so, and anything that is no distance is none. */
function covered(inset: number | undefined): number | undefined {
  if (inset === undefined) return undefined;
  return Number.isFinite(inset) ? Math.max(0, inset) : 0;
}

/** Attributes and variables that hand the covered edges to the stylesheet. */
function insetProps(top: number | undefined, bottom: number | undefined) {
  return {
    attributes: {
      "data-aiux-inset-top": top === undefined ? undefined : "",
      "data-aiux-inset-bottom": bottom === undefined ? undefined : "",
    },
    style: {
      ...(top === undefined ? undefined : { "--aiux-inset-top": `${top}px` }),
      ...(bottom === undefined
        ? undefined
        : { "--aiux-inset-bottom": `${bottom}px` }),
    },
  };
}

/**
 * Over a covered bottom edge the footer floats above the list, so the list has
 * to know how tall it is to scroll its last row clear.
 */
function useFooterHeight(root: HTMLElement | null, floating: boolean) {
  useEffect(() => {
    const footer = root?.querySelector<HTMLElement>('[data-slot="chat-footer"]');
    if (!root || !footer || !floating) return;
    const measure = () =>
      root.style.setProperty("--aiux-footer-height", `${footer.offsetHeight}px`);
    measure();
    if (typeof ResizeObserver === "undefined") return;
    const observer = new ResizeObserver(measure);
    observer.observe(footer);
    return () => observer.disconnect();
  });
}

function themeProps(theme: AiuxTheme | undefined) {
  const resolved = resolveTheme(theme);
  return {
    resolved,
    // `light` / `dark` keeps the element tokens in step with the chosen scheme.
    scheme: resolved.colorScheme,
    style: { ...themeCssVars(resolved), ...themeShadcnVars(resolved) },
  };
}

/**
 * The web renderer (plan §12): React subscription over the session snapshot
 * → DOM/ARIA output. Reads state, never mutates it — all user intent travels
 * through `onAction` so the host applies its policy and dispatches events.
 */
export function AIConversation({
  session: sessionProp,
  sessionId,
  theme: themeProp,
  context,
  capabilities,
  onAction,
  customNodes,
  mode = "fullscreen",
  composerPlaceholder,
  defaultDraft,
  showHeader = true,
  messageActions,
  topInset,
  bottomInset,
}: AIConversationProps): JSX.Element {
  // `useAiuxSession` must run unconditionally — it is a hook.
  const resolvedById = useAiuxSession(sessionId);
  const resolvedSession = sessionProp ?? resolvedById;
  if (!resolvedSession) {
    return (
      <MissingSession sessionId={sessionId} theme={themeProp} mode={mode} />
    );
  }
  return (
    <AIConversationLive
      key={sessionKey(resolvedSession)}
      session={resolvedSession}
      theme={themeProp}
      context={context}
      capabilities={capabilities}
      onAction={onAction}
      customNodes={customNodes}
      mode={mode}
      composerPlaceholder={composerPlaceholder}
      defaultDraft={defaultDraft}
      showHeader={showHeader}
      messageActions={messageActions}
      topInset={topInset}
      bottomInset={bottomInset}
    />
  );
}

function MissingSession({
  sessionId,
  theme,
  mode,
}: {
  sessionId?: string | undefined;
  theme?: AiuxTheme | undefined;
  mode: AIConversationMode;
}) {
  const { scheme, style } = themeProps(theme);
  return (
    <div
      className={`aiux aiux--${mode} aiux--empty ${scheme}`}
      data-aiux-theme={scheme}
      style={style}
    >
      <div className="aiux-empty" role="status">
        {sessionId
          ? `Waiting for session ${sessionId}…`
          : "No AIUX session connected."}
      </div>
    </div>
  );
}

function AIConversationLive({
  session,
  theme: themeProp,
  context,
  capabilities,
  onAction,
  customNodes,
  mode,
  composerPlaceholder,
  defaultDraft,
  showHeader,
  messageActions,
  topInset,
  bottomInset,
}: {
  session: AiuxSessionLike;
} & Omit<AIConversationProps, "session" | "sessionId">): JSX.Element {
  const snapshot = useSessionSnapshot(session);
  const {
    resolved: theme,
    scheme,
    style,
  } = useMemo(() => themeProps(themeProp), [themeProp]);
  const entities = useMemo(() => buildEntityIndex(snapshot), [snapshot]);
  const contextValue = useMemo(
    () => ({
      theme,
      onAction,
      entities,
      customNodes: customNodes ?? {},
      capabilityEnabled: capabilityResolver([
        ...(snapshot.session?.capabilities ?? []),
        ...(capabilities ?? []),
      ]),
    }),
    [theme, onAction, entities, customNodes, capabilities, snapshot.session],
  );
  const data = useMemo(
    () => offerMessageActions(toChatData(snapshot, { capabilities }), messageActions),
    [snapshot, capabilities, messageActions],
  );

  const contextEntities = useMemo(() => {
    const seen = new Set<string>();
    // Top-level snapshot.context is the canonical OrderedMap — context.updated
    // rewrites it, while session.context stays at its session.started value.
    // Dedupe keeps the first occurrence, so the live copy must come first.
    const merged = [
      ...(snapshot.context ?? []),
      ...(snapshot.session?.context ?? []),
      ...(context ?? []),
    ];
    return merged.filter((e) =>
      seen.has(e.id) ? false : (seen.add(e.id), true),
    );
  }, [snapshot.session, snapshot.context, context]);

  const attachmentsEnabled = contextValue.capabilityEnabled("files.upload");
  const drop = useFileDrop(
    (files) =>
      onAction?.({ id: AIUX_ACTIONS.composerAttach, payload: { files } }),
    attachmentsEnabled,
  );
  // Overlays portal into the themed root so they inherit its variables.
  const [root, setRoot] = useState<HTMLDivElement | null>(null);
  const top = covered(topInset);
  const bottom = covered(bottomInset);
  const insets = insetProps(top, bottom);
  useFooterHeight(root, bottom !== undefined);

  const title = snapshot.session?.title ?? "Conversation";

  return (
    <AiuxRenderContext.Provider value={contextValue}>
      <PortalContainerContext.Provider value={root}>
        <div
          ref={setRoot}
          className={`aiux aiux--${mode} ${scheme}${drop.active ? " aiux--drop" : ""}`}
          data-aiux-theme={scheme}
          data-aiux-density={theme.density}
          style={{ ...style, ...insets.style } as CSSProperties}
          {...insets.attributes}
          {...drop.props}
        >
          {showHeader === false ? null : (
            <header className="aiux-header">
              <h2 className="aiux-header__title">{title}</h2>
              {snapshot.activeRunId !== undefined ? (
                <span className="aiux-header__status" role="status">
                  Working…
                </span>
              ) : null}
            </header>
          )}

          <AIContextBar entities={contextEntities} />

          <ConversationBody
            snapshot={snapshot}
            data={data}
            attachmentsEnabled={attachmentsEnabled}
            composerPlaceholder={composerPlaceholder}
            defaultDraft={defaultDraft}
            // A bar of our own already takes the covered edge.
            anchorPeek={
              ANCHOR_PEEK +
              (showHeader === false && contextEntities.length === 0
                ? (top ?? 0)
                : 0)
            }
          />

          {drop.active ? (
            <div className="aiux-drop" aria-hidden>
              Drop files to attach
            </div>
          ) : null}
        </div>
      </PortalContainerContext.Provider>
    </AiuxRenderContext.Provider>
  );
}

const isVisible = (part: ChatPartData) =>
  isPassthroughPart(part) || isChatPartVisible(part);

/** A message with nothing to draw gets no row, so it leaves no gap. */
function hasRow(message: AiuxChatMessageData): boolean {
  return Boolean(
    (message.parts as ChatPartData[]).some(isVisible) ||
      message.attachments?.length ||
      message.errorText ||
      message.header ||
      message.footer,
  );
}

/** Messages, activity and composer. Needs the render context. */
function ConversationBody({
  snapshot,
  data,
  attachmentsEnabled,
  composerPlaceholder,
  defaultDraft,
  anchorPeek,
}: {
  snapshot: AiuxSnapshot;
  data: AiuxChatData;
  attachmentsEnabled: boolean;
  composerPlaceholder?: string | undefined;
  defaultDraft?: string | undefined;
  anchorPeek: number;
}) {
  const { onAction } = useAiuxRenderContext();
  const onEvent = useElementEvents();
  const renderActivity = usePartRenderer("");
  const { activity } = data;
  // Passthrough parts are outside the element contract; `isVisible` knows them.
  const { empty, thinking, suggestions, suggestionTargets } =
    getChatPresentation(data as ChatData, isVisible);
  const messages = new Map((snapshot.messages ?? []).map((m) => [m.id, m]));
  const hasActivity = activity.length > 0;

  /* Feed keyboard navigation: PageUp/PageDown step between articles,
   * Home/End jump to first/last (ARIA feed pattern). */
  const onFeedKeyDown = useCallback((e: KeyboardEvent<HTMLDivElement>) => {
    // Keys from editable controls (surface fields) stay local.
    const target = e.target as HTMLElement;
    if (target.closest?.("input, textarea, select, [contenteditable]")) return;
    const articles = Array.from(
      e.currentTarget.querySelectorAll<HTMLElement>(ARTICLE_SELECTOR),
    );
    if (articles.length === 0) return;
    const current = articles.findIndex((a) =>
      a.contains(document.activeElement),
    );
    let next: number;
    switch (e.key) {
      case "PageDown":
        next = current + 1;
        break;
      case "PageUp":
        next = current - 1;
        break;
      case "Home":
        next = 0;
        break;
      case "End":
        next = articles.length - 1;
        break;
      default:
        return;
    }
    e.preventDefault();
    articles[Math.min(Math.max(next, 0), articles.length - 1)]?.focus();
  }, []);

  return (
    <Chat className="aiux-chat">
      {empty && !hasActivity ? (
        <ChatEmpty title={empty.title} description={empty.description} />
      ) : (
        <ChatConversation
          role="presentation"
          previousItemPeek={anchorPeek}
          scrollerClassName="aiux-scroller"
          viewportProps={{
            className: "aiux-feed",
            role: "feed",
            "aria-label": "Conversation",
            "aria-busy": data.status === "streaming",
            "aria-keyshortcuts": "PageDown PageUp Home End",
            onKeyDown: onFeedKeyDown,
          }}
        >
          {data.messages.map((message) => {
            const waiting = thinking?.messageId === message.id;
            const source = messages.get(message.id);
            if (!source || (!waiting && !hasRow(message))) return null;
            return (
              <ChatItem
                key={message.id}
                messageId={message.id}
                scrollAnchor={message.role === "user"}
              >
                <AIMessage message={source} data={message} thinking={waiting} />
              </ChatItem>
            );
          })}
          {thinking && thinking.messageId === undefined && !hasActivity ? (
            <ChatItem key="aiux-thinking">
              <ChatThinking />
            </ChatItem>
          ) : null}
          {hasActivity ? (
            <ChatItem key="aiux-activity">
              <section className="aiux-activity" aria-label="Session activity">
                <ChatParts
                  parts={activity as ChatPartData[]}
                  renderPart={renderActivity}
                  onEvent={onEvent}
                />
              </section>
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
                payload: {
                  ...payload,
                  ...suggestionTargets[String(payload.suggestionId)],
                },
              }))
          }
        />
        <AIComposer
          onAction={onAction}
          placeholder={composerPlaceholder}
          defaultDraft={defaultDraft}
          attachmentsEnabled={attachmentsEnabled}
          status={data.status}
        />
      </ChatFooter>
    </Chat>
  );
}
