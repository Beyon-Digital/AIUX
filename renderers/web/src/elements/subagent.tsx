import type { StepStatus, SubagentData } from "@beyond-digital/aiux-protocol-types/elements";
import {
  BotIcon,
  CircleCheckIcon,
  CircleDotIcon,
  CircleIcon,
  CircleXIcon,
  type LucideIcon,
} from "lucide-react";
import { useState, type ComponentProps, type ReactNode } from "react";
import { Badge } from "../components/ui/badge.js";
import {
  CodeBlock,
  CodeBlockActions,
  CodeBlockContent,
  CodeBlockCopyButton,
  CodeBlockHeader,
  CodeBlockLine,
  CodeBlockTitle,
} from "../components/ui/code-block.js";
import {
  Trace,
  TraceCollapsible,
  TraceCollapsibleContent,
  TraceCollapsibleTrigger,
  TraceDescription,
  TraceIcon,
  TraceLine,
  TraceTitle,
} from "../components/ui/trace.js";
import { useHighlightedCode } from "../hooks/use-highlighted-code.js";
import { cn } from "../lib/utils.js";
import { formatDuration, type ElementViewProps } from "./shared.js";

export type SubagentPresentation = {
  title: string;
  status?: "running" | "error" | "pending" | undefined;
  description?: string | undefined;
};

/** Title and trace status for a subagent run. Unknown statuses read as pending. */
export function getSubagentPresentation(data: SubagentData): SubagentPresentation {
  const { name, status, durationMs } = data;
  const description = durationMs === undefined ? undefined : formatDuration(durationMs);

  switch (status) {
    case "complete":
      return { title: `Ran the ${name} agent`, description };
    case "error":
      return { title: `Failed to run the ${name} agent`, status: "error", description };
    case "running":
      return { title: `Running the ${name} agent`, status: "running", description };
    default:
      return { title: `Running the ${name} agent`, status: "pending", description };
  }
}

/** Icon and trace status for one call. Unknown statuses read as pending. */
function getCallPresentation(status: StepStatus): {
  icon: LucideIcon;
  status?: "running" | "error" | "pending";
} {
  switch (status) {
    case "complete":
      return { icon: CircleCheckIcon };
    case "running":
      return { icon: CircleDotIcon, status: "running" };
    case "error":
      return { icon: CircleXIcon, status: "error" };
    default:
      return { icon: CircleIcon, status: "pending" };
  }
}

export type SubagentProps = Omit<
  ComponentProps<typeof TraceCollapsible>,
  "open" | "defaultOpen" | "onOpenChange"
> & {
  /** Open state until the reader toggles; their choice wins afterwards. */
  autoOpen?: boolean | undefined;
};

/** Closed by default. */
export function Subagent({ autoOpen = false, className, ...props }: SubagentProps) {
  const [userChoice, setUserChoice] = useState<boolean>();

  return (
    <TraceCollapsible
      data-slot="subagent"
      className={cn("aie", className)}
      {...props}
      open={userChoice ?? autoOpen}
      onOpenChange={setUserChoice}
    />
  );
}

export type SubagentHeaderProps = Omit<ComponentProps<typeof TraceLine>, "title" | "status"> & {
  title: ReactNode;
  status?: "running" | "error" | "pending" | undefined;
  /** Shown as a secondary badge after the title. */
  model?: string | undefined;
  /** Shown at the end of the line, e.g. "48s". */
  description?: ReactNode | undefined;
};

export function SubagentHeader({
  title,
  status,
  model,
  description,
  children,
  ...props
}: SubagentHeaderProps) {
  return (
    <TraceCollapsibleTrigger>
      <TraceLine {...props} {...(status ? { status } : {})}>
        <TraceIcon>
          <BotIcon />
        </TraceIcon>
        <TraceTitle>{title}</TraceTitle>
        {model ? (
          <Badge variant="secondary" data-slot="subagent-model">
            {model}
          </Badge>
        ) : null}
        {description !== undefined && description !== null ? (
          <TraceDescription>{description}</TraceDescription>
        ) : null}
        {children}
      </TraceLine>
    </TraceCollapsibleTrigger>
  );
}

export function SubagentContent({
  className,
  ...props
}: ComponentProps<typeof TraceCollapsibleContent>) {
  return (
    <TraceCollapsibleContent className={cn("flex flex-col gap-3", className)} {...props} />
  );
}

export function SubagentTask({ className, ...props }: ComponentProps<"p">) {
  return (
    <p
      data-slot="subagent-task"
      className={cn("text-sm text-muted-foreground", className)}
      {...props}
    />
  );
}

export function SubagentTools({ tools, className }: { tools: string[]; className?: string | undefined }) {
  if (tools.length === 0) return null;
  return (
    <div data-slot="subagent-tools" className={cn("flex flex-wrap gap-1", className)}>
      {tools.map((tool) => (
        <Badge key={tool} variant="outline">
          {tool}
        </Badge>
      ))}
    </div>
  );
}

export type SubagentCall = { id: string; title: string; status: StepStatus };

/** The nested trace of calls the subagent made. */
export function SubagentCalls({ calls, className }: { calls: SubagentCall[]; className?: string | undefined }) {
  if (calls.length === 0) return null;
  return (
    <Trace data-slot="subagent-calls" className={className}>
      {calls.map((call) => {
        const { icon: Icon, status } = getCallPresentation(call.status);
        return (
          <TraceLine key={call.id} {...(status ? { status } : {})}>
            <TraceIcon>
              <Icon />
            </TraceIcon>
            <TraceTitle>{call.title}</TraceTitle>
          </TraceLine>
        );
      })}
    </Trace>
  );
}

/** The output as a read-only, copyable code block. */
export function SubagentOutput({ output, className }: { output: string; className?: string | undefined }) {
  const lines = useHighlightedCode(output, "text");

  return (
    <CodeBlock size="sm" className={className}>
      <CodeBlockHeader>
        <CodeBlockTitle>Output</CodeBlockTitle>
        <CodeBlockActions>
          <CodeBlockCopyButton value={output} aria-label="Copy output" />
        </CodeBlockActions>
      </CodeBlockHeader>
      <CodeBlockContent wrap className="max-h-64" aria-label="Output">
        {lines.map((line, index) => (
          <CodeBlockLine key={index}>{line}</CodeBlockLine>
        ))}
      </CodeBlockContent>
    </CodeBlock>
  );
}

/** A subagent run drawn from data. Closed until the reader expands it. */
export function SubagentView({ data, className }: ElementViewProps<SubagentData>) {
  const { title, status, description } = getSubagentPresentation(data);
  const output = typeof data.output === "string" && data.output.length > 0 ? data.output : undefined;

  return (
    <Subagent autoOpen={data.defaultOpen ?? false} className={className}>
      <SubagentHeader
        title={title}
        status={status}
        model={data.model}
        description={description}
      />
      <SubagentContent>
        {data.task ? <SubagentTask>{data.task}</SubagentTask> : null}
        <SubagentTools tools={data.tools ?? []} />
        <SubagentCalls calls={data.calls ?? []} />
        {output !== undefined ? <SubagentOutput output={output} /> : null}
      </SubagentContent>
    </Subagent>
  );
}
