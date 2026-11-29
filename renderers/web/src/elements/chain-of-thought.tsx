import type {
  ChainOfThoughtData,
  ChainOfThoughtStepData,
  StepStatus,
} from "@beyond-digital/aiux-protocol-types/elements";
import {
  CircleCheckIcon,
  CircleDotIcon,
  CircleIcon,
  CircleXIcon,
  type LucideIcon,
} from "lucide-react";
import { useState, type ComponentProps, type ReactNode } from "react";
import { Badge } from "../components/ui/badge.js";
import {
  TraceCollapsible,
  TraceCollapsibleContent,
  TraceCollapsibleTrigger,
  TraceIcon,
  TraceLine,
  TraceTitle,
} from "../components/ui/trace.js";
import { cn } from "../lib/utils.js";
import type { ElementViewProps } from "./shared.js";

export type ChainOfThoughtPresentation = {
  title: string;
  /** Shimmers the trigger while the chain is still running. */
  status?: "running" | undefined;
};

/** Trigger title and status. `data.title` replaces the derived title. */
export function getChainOfThoughtPresentation(data: ChainOfThoughtData): ChainOfThoughtPresentation {
  const running = data.running === true;
  const count = data.steps.length;
  const title =
    data.title ??
    (running ? "Researching" : `Researched in ${count} ${count === 1 ? "step" : "steps"}`);
  return running ? { title, status: "running" } : { title };
}

const stepIcons: Record<StepStatus, LucideIcon> = {
  complete: CircleCheckIcon,
  running: CircleDotIcon,
  error: CircleXIcon,
  pending: CircleIcon,
};

/** Trace status per step. Complete steps carry no status. */
const stepTraceStatus: Partial<Record<StepStatus, "running" | "error" | "pending">> = {
  running: "running",
  error: "error",
  pending: "pending",
};

export type ChainOfThoughtProps = Omit<
  ComponentProps<typeof TraceCollapsible>,
  "open" | "defaultOpen" | "onOpenChange"
> & {
  /** Open state until the reader toggles; their choice wins afterwards. */
  autoOpen?: boolean | undefined;
};

export function ChainOfThought({ autoOpen = false, className, ...props }: ChainOfThoughtProps) {
  const [userChoice, setUserChoice] = useState<boolean>();

  return (
    <TraceCollapsible
      data-slot="chain-of-thought"
      className={cn("aie", className)}
      {...props}
      open={userChoice ?? autoOpen}
      onOpenChange={setUserChoice}
    />
  );
}

export type ChainOfThoughtTriggerProps = {
  title: ReactNode;
  status?: "running" | undefined;
  className?: string | undefined;
};

export function ChainOfThoughtTrigger({ title, status, className }: ChainOfThoughtTriggerProps) {
  return (
    <TraceCollapsibleTrigger className={className}>
      <TraceLine {...(status ? { status } : {})}>
        <TraceTitle>{title}</TraceTitle>
      </TraceLine>
    </TraceCollapsibleTrigger>
  );
}

export function ChainOfThoughtContent({
  className,
  ...props
}: ComponentProps<typeof TraceCollapsibleContent>) {
  return (
    <TraceCollapsibleContent className={cn("flex flex-col gap-3", className)} {...props} />
  );
}

export type ChainOfThoughtStepProps = ChainOfThoughtStepData & {
  className?: string | undefined;
};

/** One step: a trace line, then its detail and result badges. */
export function ChainOfThoughtStep({
  title,
  status,
  detail,
  results,
  className,
}: ChainOfThoughtStepProps) {
  const Icon = stepIcons[status] ?? CircleIcon;
  const traceStatus = stepTraceStatus[status];
  const hasResults = results !== undefined && results.length > 0;

  return (
    <div data-slot="chain-of-thought-step" className={cn("flex flex-col gap-2", className)}>
      <TraceLine {...(traceStatus ? { status: traceStatus } : {})} data-step-status={status}>
        <TraceIcon>
          <Icon />
        </TraceIcon>
        <TraceTitle>{title}</TraceTitle>
      </TraceLine>
      {detail ? <p className="ps-6 text-sm leading-relaxed text-muted-foreground">{detail}</p> : null}
      {hasResults ? (
        <div className="flex flex-wrap gap-1 ps-6">
          {results.map((result) => (
            <Badge key={result} variant="secondary">
              {result}
            </Badge>
          ))}
        </div>
      ) : null}
    </div>
  );
}

/** A chain of thought drawn from data. */
export function ChainOfThoughtView({
  data,
  className,
}: ElementViewProps<ChainOfThoughtData>) {
  const { title, status } = getChainOfThoughtPresentation(data);

  return (
    <ChainOfThought className={className} autoOpen={data.defaultOpen ?? data.running ?? false}>
      <ChainOfThoughtTrigger title={title} status={status} />
      <ChainOfThoughtContent>
        {data.steps.map((step) => (
          <ChainOfThoughtStep key={step.id} {...step} />
        ))}
      </ChainOfThoughtContent>
    </ChainOfThought>
  );
}
