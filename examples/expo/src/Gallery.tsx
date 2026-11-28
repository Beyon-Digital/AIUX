import { useState, type ReactNode } from "react";
import { SectionList, StyleSheet, Text, View } from "react-native";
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

/** Every element fixture, mounted as its own native view. */
export function Gallery({ dark }: { dark: boolean }) {
  const [lastEvent, setLastEvent] = useState("None yet");
  const scheme = dark ? "dark" : "light";
  const colors = PALETTES[scheme];
  const shared: SharedProps = {
    theme: { colorScheme: scheme },
    onEvent: ({ action, payload }) =>
      setLastEvent(`${action} ${JSON.stringify(payload)}`),
  };

  return (
    <View style={[styles.root, { backgroundColor: colors.background }]}>
      <Text
        style={[styles.event, { color: colors.meta, borderColor: colors.border }]}
        accessibilityLiveRegion="polite"
        numberOfLines={2}
      >
        Last event: {lastEvent}
      </Text>
      <SectionList
        sections={SECTIONS}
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
          <View style={styles.item}>
            <Text style={[styles.caption, { color: colors.meta }]}>
              {item.name}
            </Text>
            {/* Chat fills its host, so the gallery gives it a height. */}
            <View
              style={
                title === "Chat"
                  ? [styles.chat, { borderColor: colors.border }]
                  : undefined
              }
            >
              {item.render(shared)}
            </View>
          </View>
        )}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1 },
  event: {
    paddingHorizontal: 16,
    paddingVertical: 8,
    borderBottomWidth: StyleSheet.hairlineWidth,
    fontSize: 12,
    lineHeight: 16,
  },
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
});
