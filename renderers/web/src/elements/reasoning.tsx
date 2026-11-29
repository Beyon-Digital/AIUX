import type { ReasoningData } from "@beyond-digital/aiux-protocol-types/elements";
import { CircleCheckIcon } from "lucide-react";
import { createContext, useContext, useState, type ComponentProps } from "react";
import { Spinner } from "../components/ui/spinner.js";
import {
  TraceCollapsible,
  TraceCollapsibleContent,
  TraceCollapsibleTrigger,
  TraceIcon,
  TraceLine,
  TraceTitle,
} from "../components/ui/trace.js";
import { cn } from "../lib/utils.js";
import { Response } from "./markdown.jsx";
import { type ElementViewProps } from "./shared.js";

export type ReasoningPresentation = {
  title: string;
  /** Shimmers the title while the model is still thinking. */
  status?: "running" | undefined;
};

type ReasoningState = {
  streaming?: boolean | undefined;
  durationMs?: number | undefined;
};

/** "Thinking" while streaming, then "Thought" or "Thought for Ns" (whole seconds, at least 1). */
export function getReasoningPresentation({
  streaming = false,
  durationMs,
}: ReasoningState): ReasoningPresentation {
  if (streaming) return { title: "Thinking", status: "running" };
  if (durationMs === undefined) return { title: "Thought" };
  return { title: `Thought for ${Math.max(1, Math.round(durationMs / 1000))}s` };
}

const ReasoningContext = createContext<ReasoningState & { collapsible: boolean }>({
  collapsible: true,
});

export type ReasoningProps = Omit<
  ComponentProps<typeof TraceCollapsible>,
  "open" | "defaultOpen" | "onOpenChange"
> &
  ReasoningState & {
    /** False renders a plain line: no trigger and no content. */
    collapsible?: boolean | undefined;
    /** Open while streaming, closed after, unless set. The reader's toggle wins. */
    autoOpen?: boolean | undefined;
  };

export function Reasoning({
  streaming = false,
  durationMs,
  collapsible = true,
  autoOpen,
  className,
  ...props
}: ReasoningProps) {
  const [userChoice, setUserChoice] = useState<boolean>();

  return (
    <ReasoningContext.Provider value={{ streaming, durationMs, collapsible }}>
      <TraceCollapsible
        data-slot="reasoning"
        className={cn("aie", className)}
        {...props}
        open={userChoice ?? (autoOpen ?? streaming)}
        onOpenChange={setUserChoice}
      />
    </ReasoningContext.Provider>
  );
}

export type ReasoningTriggerProps = Omit<
  ComponentProps<typeof TraceCollapsibleTrigger>,
  "asChild"
>;

export function ReasoningTrigger({ className, ...props }: ReasoningTriggerProps) {
  const { streaming, durationMs, collapsible } = useContext(ReasoningContext);
  const { title, status } = getReasoningPresentation({ streaming, durationMs });
  const line = (
    <TraceLine {...(status ? { status } : {})}>
      <TraceIcon>{streaming ? <Spinner /> : <CircleCheckIcon />}</TraceIcon>
      <TraceTitle>{title}</TraceTitle>
    </TraceLine>
  );

  if (!collapsible) return line;
  return (
    <TraceCollapsibleTrigger className={className} {...props}>
      {line}
    </TraceCollapsibleTrigger>
  );
}

export function ReasoningContent({
  className,
  children,
  ...props
}: ComponentProps<typeof TraceCollapsibleContent>) {
  const { collapsible } = useContext(ReasoningContext);
  if (!collapsible) return null;
  return (
    <TraceCollapsibleContent className={cn("flex flex-col gap-2", className)} {...props}>
      {children}
    </TraceCollapsibleContent>
  );
}

/** Reasoning drawn from data. Text is markdown; no text yet shows a plain "Thinking" line. */
export function ReasoningView({
  data,
  onEvent,
  className,
}: ElementViewProps<ReasoningData>) {
  const hasText = data.text.trim().length > 0;
  // Nothing to show once streaming has stopped with no text.
  if (!hasText && !data.streaming) return null;

  return (
    <Reasoning
      streaming={data.streaming ?? false}
      durationMs={data.durationMs}
      autoOpen={data.defaultOpen}
      collapsible={hasText}
      className={className}
    >
      <ReasoningTrigger />
      <ReasoningContent>
        <Response streaming={data.streaming ?? false} onEvent={onEvent}>
          {data.text}
        </Response>
      </ReasoningContent>
    </Reasoning>
  );
}
