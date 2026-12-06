import "@beyond-digital/aiux-web/styles.css";

import {
  AIConversation as WebConversation,
  type AiuxAction,
} from "@beyond-digital/aiux-web";
import { useEffect, useMemo, useRef, useState } from "react";
import { useColorScheme, View } from "react-native";

import type { AIConversationProps } from "./AIConversation";
import type {
  AIUXComposerToolbarSpec,
  AIUXMessageActionsSpec,
  AIUXSnapshot,
} from "./types";
import { toWebTheme } from "./webConversationTheme";
import type { WebSessionView } from "./webModule";
import { webModule, webSessions } from "./webRuntime";

/** Matches the native views' `onSnapshot` coalescing. */
const SNAPSHOT_THROTTLE_MS = 150;

// Like the native view, `fullscreen` fills the host's box, not the viewport.
const HOST_CSS = `
[data-aiux-expo] > .aiux--fullscreen { flex: 1 1 0; block-size: auto; min-block-size: 0; }
[data-aiux-expo="no-composer"] .aiux-composer { display: none; }
`;

/** The native views take JSON, so a host may pass it here too. */
function parseActions(
  actions: AIUXMessageActionsSpec | string | undefined,
): AIUXMessageActionsSpec | undefined {
  if (typeof actions !== "string") return actions;
  try {
    return JSON.parse(actions) as AIUXMessageActionsSpec;
  } catch {
    return undefined;
  }
}

function attachHidden(
  toolbar: AIUXComposerToolbarSpec | string | undefined,
): boolean {
  if (typeof toolbar !== "string") return toolbar?.attach === false;
  try {
    return (JSON.parse(toolbar) as AIUXComposerToolbarSpec).attach === false;
  } catch {
    return false;
  }
}

/**
 * The web `AIConversation`: `@beyond-digital/aiux-web` over the wasm session
 * bound to `sessionId`. Of `composerToolbar`, web supports `attach` only. The
 * web composer is always solid, so `composerStyle` has nothing to change.
 */
export function AIConversation(props: AIConversationProps) {
  const {
    sessionId,
    theme,
    context,
    capabilities,
    title,
    mode = "fullscreen",
    showComposer = true,
    composerToolbar,
    composerPlaceholder,
    defaultDraft,
    showHeader = true,
    topInset,
    bottomInset,
    messageActions,
    onAction,
    onError,
    onSnapshot,
    style,
    fallback = null,
    children,
  } = props;

  const [bound, setBound] = useState<{
    sessionId: string;
    view: WebSessionView;
  }>();
  const view = bound?.sessionId === sessionId ? bound.view : undefined;
  const callbacks = useRef({ onError, onSnapshot });
  callbacks.current = { onError, onSnapshot };

  useEffect(() => {
    const unwatch = webModule.watchSession(sessionId, (next) =>
      setBound({ sessionId, view: next }),
    );
    const unwatchErrors = webModule.watchErrors(sessionId, (error) =>
      callbacks.current.onError?.(error),
    );
    return () => {
      unwatch();
      unwatchErrors();
    };
  }, [sessionId]);

  useEffect(() => {
    const report = (code: string) => (error: unknown) =>
      callbacks.current.onError?.({
        code,
        message: error instanceof Error ? error.message : String(error),
      });
    void webSessions
      .createAIUXSession({ sessionId })
      .catch(report("session.create.failed"));
    if (
      context !== undefined ||
      capabilities !== undefined ||
      title !== undefined
    ) {
      void webSessions
        .createAIUXSession({ sessionId, title, context, capabilities })
        .catch(report("session.bootstrap.failed"));
    }
  }, [sessionId]); // eslint-disable-line react-hooks/exhaustive-deps

  const wantsSnapshots = onSnapshot !== undefined;
  useEffect(() => {
    if (!view || !wantsSnapshots) return;
    let latest = view.snapshot();
    let timer: ReturnType<typeof setTimeout> | undefined;
    const schedule = () => {
      timer ??= setTimeout(() => {
        timer = undefined;
        callbacks.current.onSnapshot?.(latest as AIUXSnapshot);
      }, SNAPSHOT_THROTTLE_MS);
    };
    schedule();
    const unsubscribe = view.subscribe((next) => {
      latest = next;
      schedule();
    });
    return () => {
      unsubscribe();
      clearTimeout(timer);
    };
  }, [view, wantsSnapshots]);

  const systemDark = useColorScheme() === "dark";
  const webTheme = useMemo(
    () => toWebTheme(theme, systemDark),
    [theme, systemDark],
  );
  const offered = useMemo(() => parseActions(messageActions), [messageActions]);
  const noAttach = attachHidden(composerToolbar);
  const rendererCapabilities = useMemo(
    () => (noAttach ? [{ id: "files.upload", enabled: false }] : undefined),
    [noAttach],
  );

  if (!view) return <View style={style}>{fallback}</View>;

  return (
    <View style={style}>
      <style>{HOST_CSS}</style>
      <div
        data-aiux-expo={showComposer ? "" : "no-composer"}
        style={{
          display: "flex",
          flexDirection: "column",
          flex: 1,
          minHeight: 0,
        }}
      >
        <WebConversation
          session={view}
          theme={webTheme}
          mode={mode}
          capabilities={rendererCapabilities}
          composerPlaceholder={composerPlaceholder}
          defaultDraft={defaultDraft}
          showHeader={showHeader}
          topInset={topInset}
          bottomInset={bottomInset}
          messageActions={offered}
          onAction={(action: AiuxAction) =>
            onAction?.({ id: action.id, payload: { ...action.payload } })
          }
        />
      </div>
      {children}
    </View>
  );
}
