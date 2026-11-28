import { useEffect, useMemo, useRef, useState } from "react";
import {
  Appearance,
  Platform,
  SafeAreaView,
  StatusBar,
  StyleSheet,
  Switch,
  Text,
  View,
} from "react-native";
import {
  AIConversation,
  createAIUXSession,
  type AIUXErrorInfo,
} from "@beyond-digital/aiux-expo";

import { DemoController } from "./DemoController";
import { Gallery } from "./Gallery";
import { exampleTheme } from "./theme";

const SESSION_ID = "s1";
// The session-driven conversation is a native view; web shows the elements.
const HAS_CONVERSATION = Platform.OS !== "web";

export default function App() {
  const [ready, setReady] = useState(false);
  const [dark, setDark] = useState(
    () => Appearance.getColorScheme() === "dark",
  );
  const [error, setError] = useState<AIUXErrorInfo | null>(null);
  const controller = useRef<DemoController | null>(null);
  // Live mode streams real OpenRouter completions; the key is inline-bundled
  // by expo at build time (EXPO_PUBLIC_*), never committed.
  const liveKey = process.env.EXPO_PUBLIC_OPEN_ROUTER;
  const liveModel = process.env.EXPO_PUBLIC_OPENROUTER_MODEL ?? "openrouter/free";
  const [live, setLive] = useState(false);
  const [gallery, setGallery] = useState(!HAS_CONVERSATION);
  // Mirror the selection in a ref — a toggle before `create` resolves has
  // no controller yet; creation applies the latest selection after.
  const liveRef = useRef(live);
  liveRef.current = live;

  const toggleLive = (value: boolean) => {
    setLive(value);
    controller.current?.setLive(value, liveKey, liveModel);
  };

  const theme = useMemo(
    () => ({
      ...exampleTheme,
      colorScheme: dark ? ("dark" as const) : ("light" as const),
    }),
    [dark],
  );

  useEffect(() => {
    if (!HAS_CONVERSATION) return;
    let cancelled = false;
    void createAIUXSession({ sessionId: SESSION_ID })
      .then(async () => {
        if (cancelled) return;
        controller.current = await DemoController.create(SESSION_ID);
        controller.current.setLive(liveRef.current, liveKey, liveModel);
        setReady(true);
      })
      .catch((cause: unknown) => {
        if (cancelled) return;
        setError({
          code: "session.create.failed",
          message: cause instanceof Error ? cause.message : String(cause),
        });
      });
    return () => {
      cancelled = true;
      controller.current?.close();
      controller.current = null;
    };
  }, []);

  return (
    <SafeAreaView
      style={[styles.root, dark && styles.rootDark]}
      accessibilityLabel="aiux example app"
    >
      <StatusBar barStyle={dark ? "light-content" : "dark-content"} />
      <View style={[styles.header, dark && styles.headerDark]}>
        {HAS_CONVERSATION ? (
          <View style={styles.toggle}>
            <Text style={[styles.toggleLabel, dark && styles.titleDark]}>
              Elements
            </Text>
            <Switch
              value={gallery}
              onValueChange={setGallery}
              accessibilityLabel="show element gallery"
            />
          </View>
        ) : null}
        {liveKey && HAS_CONVERSATION ? (
          <View style={styles.toggle}>
            <Text style={[styles.toggleLabel, dark && styles.titleDark]}>
              Live
            </Text>
            <Switch
              value={live}
              onValueChange={toggleLive}
              accessibilityLabel="toggle live mode"
            />
          </View>
        ) : null}
        <View style={styles.toggle}>
          <Text style={[styles.toggleLabel, dark && styles.titleDark]}>
            Dark
          </Text>
          <Switch
            value={dark}
            onValueChange={setDark}
            accessibilityLabel="toggle dark mode"
          />
        </View>
      </View>

      {error ? (
        <View style={styles.errorBox} accessibilityLabel="module error">
          <Text style={styles.errorText}>
            {error.code}: {error.message}
          </Text>
        </View>
      ) : null}

      <View style={styles.surface}>
        {gallery ? (
          <Gallery dark={dark} />
        ) : ready ? (
          <AIConversation
            sessionId={SESSION_ID}
            theme={theme}
            mode="fullscreen"
            composerToolbar={{
              // Composer customization contract: hide built-ins by passing
              // false, append host-owned tools that emit their action id.
              extra: [
                { id: "aiux.composer.docs", label: "Docs", glyph: "doc" },
              ],
            }}
            onAction={(action) => controller.current?.onAction(action)}
            onError={setError}
            style={styles.conversation}
          />
        ) : (
          <Text
            style={[styles.loading, dark && styles.titleDark]}
            accessibilityLabel="loading session"
          >
            Starting AIUX session…
          </Text>
        )}
      </View>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  root: {
    flex: 1,
    backgroundColor: "#FFFFFF",
    // Android draws edge to edge and `SafeAreaView` only insets on iOS.
    paddingTop: Platform.OS === "android" ? (StatusBar.currentHeight ?? 0) : 0,
    // The gesture navigation bar.
    paddingBottom: Platform.OS === "android" ? 24 : 0,
  },
  // The dark background token, so safe areas match the elements.
  rootDark: { backgroundColor: "#0A0A0A" },
  header: {
    flexDirection: "row",
    alignItems: "center",
    justifyContent: "flex-end",
    gap: 16,
    paddingHorizontal: 16,
    paddingVertical: 6,
    borderBottomWidth: StyleSheet.hairlineWidth,
    borderBottomColor: "#D8DCE3",
  },
  headerDark: { borderBottomColor: "#2A2F38" },
  titleDark: { color: "#E8EAED" },
  toggle: { flexDirection: "row", alignItems: "center", gap: 8 },
  toggleLabel: { fontSize: 13, color: "#3C4450" },
  surface: { flex: 1 },
  conversation: { flex: 1 },
  loading: { padding: 24, fontSize: 14, color: "#3C4450" },
  errorBox: {
    margin: 12,
    padding: 12,
    borderRadius: 8,
    backgroundColor: "#FDECEC",
  },
  errorText: { color: "#B3261E", fontSize: 13 },
});
