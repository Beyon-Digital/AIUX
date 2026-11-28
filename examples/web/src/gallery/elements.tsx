import {
  ChainOfThoughtView,
  ChatView,
  CheckpointView,
  ConfirmationView,
  ContextView,
  FileTreeView,
  InlineCitationView,
  MessageView,
  ModelSelectorView,
  PlanView,
  PromptInputView,
  QueueView,
  ReasoningView,
  SourcesView,
  StackTraceView,
  SubagentView,
  SuggestionView,
  TaskView,
  TerminalView,
  TestResultsView,
  ToolView,
  type ElementViewProps,
} from "@beyond-digital/aiux-web/elements";
import type { ComponentType } from "react";

type View = ComponentType<ElementViewProps<never>>;

/** Fixture id to the data view that draws it. */
const views: Record<string, View> = {
  "chain-of-thought": ChainOfThoughtView,
  chat: ChatView,
  checkpoint: CheckpointView,
  confirmation: ConfirmationView,
  context: ContextView,
  "file-tree": FileTreeView,
  "inline-citation": InlineCitationView,
  message: MessageView,
  "model-selector": ModelSelectorView,
  plan: PlanView,
  "prompt-input": PromptInputView,
  queue: QueueView,
  reasoning: ReasoningView,
  sources: SourcesView,
  "stack-trace": StackTraceView,
  subagent: SubagentView,
  suggestion: SuggestionView,
  task: TaskView,
  terminal: TerminalView,
  "test-results": TestResultsView,
  tool: ToolView,
};

type Fixture = { cases: { name: string; data: unknown }[] };

const files = import.meta.glob<Fixture>("../../../../design/fixtures/elements/*.json", {
  eager: true,
  import: "default",
});

export type GalleryElement = {
  id: string;
  View: View | undefined;
  cases: Fixture["cases"];
};

/** One entry per fixture file, so a new fixture shows up even before its view is listed. */
export const elements: GalleryElement[] = Object.entries(files)
  .map(([path, fixture]) => {
    const id = path.slice(path.lastIndexOf("/") + 1, -".json".length);
    return { id, View: views[id], cases: fixture.cases };
  })
  .sort((a, b) => a.id.localeCompare(b.id));
