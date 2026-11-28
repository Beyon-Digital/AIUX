import { useEffect, useState, type ReactNode } from "react";
import {
  Pressable,
  ScrollView,
  SectionList,
  StyleSheet,
  Switch,
  Text,
  View,
} from "react-native";
import {
  AIChainOfThought,
  AIChat,
  AICheckpoint,
  AIConfirmation,
  AIContext,
  AIFileTree,
  AIInlineCitation,
  AIMessage,
  AIModelSelector,
  AIPlan,
  AIPromptInput,
  AIQueue,
  AIReasoning,
  AISources,
  AIStackTrace,
  AISubagent,
  AISuggestion,
  AITask,
  AITerminal,
  AITestResults,
  AITool,
  type AIElementComponent,
  type AIElementProps,
} from "@beyond-digital/aiux-expo/elements";

import chainOfThought from "../../../design/fixtures/elements/chain-of-thought.json";
import chat from "../../../design/fixtures/elements/chat.json";
import checkpoint from "../../../design/fixtures/elements/checkpoint.json";
import confirmation from "../../../design/fixtures/elements/confirmation.json";
import context from "../../../design/fixtures/elements/context.json";
import fileTree from "../../../design/fixtures/elements/file-tree.json";
import inlineCitation from "../../../design/fixtures/elements/inline-citation.json";
import message from "../../../design/fixtures/elements/message.json";
import modelSelector from "../../../design/fixtures/elements/model-selector.json";
import plan from "../../../design/fixtures/elements/plan.json";
import promptInput from "../../../design/fixtures/elements/prompt-input.json";
import queue from "../../../design/fixtures/elements/queue.json";
import reasoning from "../../../design/fixtures/elements/reasoning.json";
import sources from "../../../design/fixtures/elements/sources.json";
import stackTrace from "../../../design/fixtures/elements/stack-trace.json";
import subagent from "../../../design/fixtures/elements/subagent.json";
import suggestion from "../../../design/fixtures/elements/suggestion.json";
import task from "../../../design/fixtures/elements/task.json";
import terminal from "../../../design/fixtures/elements/terminal.json";
import testResults from "../../../design/fixtures/elements/test-results.json";
import tool from "../../../design/fixtures/elements/tool.json";

type SharedProps = Pick<AIElementProps<unknown>, "onEvent" | "theme">;

interface Fixture {
  cases: { name: string; data: unknown }[];
}

interface Case {
  key: string;
  name: string;
  render: (props: SharedProps) => ReactNode;
}

function section<T>(
  title: string,
  Element: AIElementComponent<T>,
  fixture: Fixture,
) {
  return {
    title,
    data: fixture.cases.map<Case>(({ name, data }) => ({
      key: `${title}: ${name}`,
      name,
      render: (props) => <Element data={data as T} {...props} />,
    })),
  };
}

const SECTIONS = [
  section("Chain of thought", AIChainOfThought, chainOfThought),
  section("Chat", AIChat, chat),
  section("Checkpoint", AICheckpoint, checkpoint),
  section("Confirmation", AIConfirmation, confirmation),
  section("Context", AIContext, context),
  section("File tree", AIFileTree, fileTree),
  section("Inline citation", AIInlineCitation, inlineCitation),
  section("Message", AIMessage, message),
  section("Model selector", AIModelSelector, modelSelector),
  section("Plan", AIPlan, plan),
  section("Prompt input", AIPromptInput, promptInput),
  section("Queue", AIQueue, queue),
  section("Reasoning", AIReasoning, reasoning),
  section("Sources", AISources, sources),
  section("Stack trace", AIStackTrace, stackTrace),
  section("Subagent", AISubagent, subagent),
  section("Suggestion", AISuggestion, suggestion),
  section("Task", AITask, task),
  section("Terminal", AITerminal, terminal),
  section("Test results", AITestResults, testResults),
  section("Tool", AITool, tool),
];

/** Colours from design/tokens, so the chrome matches the elements. */
const PALETTES = {
  light: { background: "#FFFFFF", text: "#0A0A0A", meta: "#6C6C6C", border: "#E5E5E5" },
  dark: { background: "#0A0A0A", text: "#FAFAFA", meta: "#A1A1A1", border: "#262626" },
};

const LIVE = "Live";
const ALL = "All";
const FILTERS = [ALL, LIVE, ...SECTIONS.map((entry) => entry.title)];

const STREAM_WORDS = (
  "Reading the retry helper first. It retries every failure, including " +
  "validation errors, so a bad request is sent four times. The fix is to " +
  "retry only timeouts and 5xx responses, add jitter to the backoff, and " +
  "keep the idempotency key stable across attempts. Then the webhook test " +
  "needs a fake clock so it does not wait on real delays."
).split(" ");

type Colors = (typeof PALETTES)["light"];

/** An element with its laid-out height, so sizing can be checked by eye. */
function Measured({
  name,
  bounds,
  colors,
  frame,
  children,
}: {
  name: string;
  bounds: boolean;
  colors: Colors;
  frame?: boolean;
  children: ReactNode;
}) {
  const [height, setHeight] = useState<number>();
  return (
    <View style={styles.item}>
      <Text style={[styles.caption, { color: colors.meta }]}>
        {name}
        {height === undefined ? "" : ` (height ${Math.round(height)})`}
      </Text>
      <View
        onLayout={(event) => setHeight(event.nativeEvent.layout.height)}
        style={[
          frame ? [styles.chat, { borderColor: colors.border }] : undefined,
          bounds ? [styles.bounds, { borderColor: colors.meta }] : undefined,
        ]}
      >
        {children}
      </View>
      {/* Sits directly under the element: overlap or a gap shows here. */}
      {bounds ? (
        <Text style={[styles.caption, { color: colors.meta }]}>
          End of element
        </Text>
      ) : null}
    </View>
  );
}

/** Streams text into one element, so its height can be watched growing. */
function StreamingDemo({
  bounds,
  colors,
  shared,
}: {
  bounds: boolean;
  colors: Colors;
  shared: SharedProps;
}) {
  const [count, setCount] = useState(0);
  const [running, setRunning] = useState(false);
  const done = count >= STREAM_WORDS.length;

  useEffect(() => {
    if (!running || done) return;
    const timer = setTimeout(() => setCount((value) => value + 2), 250);
    return () => clearTimeout(timer);
  }, [running, done, count]);

  const text = STREAM_WORDS.slice(0, count).join(" ");
  return (
    <View>
      <View style={styles.actions}>
        <GalleryButton
          label={running && !done ? "Pause" : "Stream"}
          colors={colors}
          onPress={() => {
            if (done) setCount(0);
            setRunning(done || !running);
          }}
        />
        <GalleryButton
          label="Reset"
          colors={colors}
          onPress={() => {
            setRunning(false);
            setCount(0);
          }}
        />
      </View>
      <Measured name="streaming reasoning" bounds={bounds} colors={colors}>
        <AIReasoning
          data={{ text, streaming: running && !done, defaultOpen: true }}
          {...shared}
        />
      </Measured>
      <Measured name="streaming message" bounds={bounds} colors={colors}>
        <AIMessage
          data={{
            id: "live",
            role: "assistant",
            text,
            streaming: running && !done,
            actions: ["copy", "retry"],
          }}
          {...shared}
        />
      </Measured>
    </View>
  );
}

function GalleryButton({
  label,
  selected = false,
  colors,
  onPress,
}: {
  label: string;
  selected?: boolean;
  colors: Colors;
  onPress: () => void;
}) {
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityState={{ selected }}
      onPress={onPress}
      style={[
        styles.button,
        { borderColor: selected ? colors.text : colors.border },
      ]}
    >
      <Text style={[styles.buttonLabel, { color: colors.text }]}>{label}</Text>
    </Pressable>
  );
}

/** Every element fixture, mounted as its own native view. */
export function Gallery({ dark }: { dark: boolean }) {
  const [lastEvent, setLastEvent] = useState("None yet");
  const [filter, setFilter] = useState(ALL);
  const [bounds, setBounds] = useState(false);
  const scheme = dark ? "dark" : "light";
  const colors = PALETTES[scheme];
  const shared: SharedProps = {
    theme: { colorScheme: scheme },
    onEvent: ({ action, payload }) =>
      setLastEvent(`${action} ${JSON.stringify(payload)}`),
  };
  const sections =
    filter === ALL
      ? SECTIONS
      : SECTIONS.filter((entry) => entry.title === filter);

  return (
    <View style={[styles.root, { backgroundColor: colors.background }]}>
      <View style={[styles.toolbar, { borderColor: colors.border }]}>
        <ScrollView
          horizontal
          showsHorizontalScrollIndicator={false}
          contentContainerStyle={styles.filters}
        >
          {FILTERS.map((name) => (
            <GalleryButton
              key={name}
              label={name}
              selected={filter === name}
              colors={colors}
              onPress={() => setFilter(name)}
            />
          ))}
        </ScrollView>
        <View style={styles.status}>
          <Text
            style={[styles.event, { color: colors.meta }]}
            accessibilityLiveRegion="polite"
            numberOfLines={2}
          >
            Last event: {lastEvent}
          </Text>
          <Text style={[styles.caption, { color: colors.meta }]}>Bounds</Text>
          <Switch
            value={bounds}
            onValueChange={setBounds}
            accessibilityLabel="show element bounds"
          />
        </View>
      </View>
      {filter === LIVE ? (
        <ScrollView contentContainerStyle={styles.content}>
          <StreamingDemo bounds={bounds} colors={colors} shared={shared} />
        </ScrollView>
      ) : (
        <SectionList
          // A new list per filter, so every element lays out from scratch.
          key={filter}
          sections={sections}
          keyExtractor={(item) => item.key}
          contentContainerStyle={styles.content}
          stickySectionHeadersEnabled={false}
          keyboardShouldPersistTaps="handled"
          renderSectionHeader={({ section: { title } }) => (
            <Text
              style={[styles.title, { color: colors.text }]}
              accessibilityRole="header"
            >
              {title}
            </Text>
          )}
          renderItem={({ item, section: { title } }) => (
            // Chat fills its host, so the gallery gives it a height.
            <Measured
              name={item.name}
              bounds={bounds}
              colors={colors}
              frame={title === "Chat"}
            >
              {item.render(shared)}
            </Measured>
          )}
        />
      )}
    </View>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1 },
  toolbar: { borderBottomWidth: StyleSheet.hairlineWidth },
  filters: { gap: 8, paddingHorizontal: 16, paddingTop: 8 },
  button: {
    minHeight: 40,
    justifyContent: "center",
    paddingHorizontal: 12,
    borderWidth: 1,
    borderRadius: 8,
  },
  buttonLabel: { fontSize: 14, lineHeight: 20, fontWeight: "500" },
  status: {
    flexDirection: "row",
    alignItems: "center",
    gap: 8,
    paddingHorizontal: 16,
    paddingVertical: 8,
  },
  event: { flex: 1, fontSize: 12, lineHeight: 16 },
  actions: { flexDirection: "row", gap: 8, marginTop: 16 },
  content: {
    width: "100%",
    maxWidth: 720,
    alignSelf: "center",
    paddingHorizontal: 16,
    paddingBottom: 32,
  },
  title: { marginTop: 32, fontSize: 20, lineHeight: 28, fontWeight: "600" },
  item: { marginTop: 16, gap: 8 },
  caption: { fontSize: 12, lineHeight: 16 },
  chat: { height: 480, borderWidth: 1, borderRadius: 8, overflow: "hidden" },
  bounds: { borderWidth: StyleSheet.hairlineWidth },
});
