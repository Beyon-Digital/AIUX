import type { ToolData } from "@beyond-digital/aiux-protocol-types/elements";
import { TerminalIcon } from "lucide-react";
import { createContext, useContext, useState, type ComponentProps, type ReactNode } from "react";
import { Button } from "../components/ui/button.js";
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
  Item,
  ItemActions,
  ItemContent,
  ItemDescription,
  ItemMedia,
  ItemTitle,
} from "../components/ui/item.js";
import {
  TraceCollapsible,
  TraceCollapsibleContent,
  TraceCollapsibleTrigger,
  TraceIcon,
  TraceLine,
  TraceTitle,
} from "../components/ui/trace.js";
import { useHighlightedCode } from "../hooks/use-highlighted-code.js";
import { cn } from "../lib/utils.js";
import { emit, type ElementEvent, type ElementViewProps } from "./shared.js";

export type ToolPresentation = {
  title: string;
  /** Absent once the call has settled, and while it waits for approval. */
  status?: "running" | "error";
};

/** Title and trace status for a tool call. `data.title` replaces the derived title. */
export function getToolPresentation(data: ToolData): ToolPresentation {
  const { name, title } = data;
  const failed: ToolPresentation = {
    title: title ?? `Failed to run ${name}`,
    status: "error",
  };
  const running: ToolPresentation = { title: title ?? `Running ${name}`, status: "running" };

  switch (data.state) {
    case "approval-requested":
      return { title: data.approval?.title ?? title ?? `Run ${name}?` };
    case "approval-responded":
      return running;
    case "output-available":
      return { title: title ?? `Ran ${name}` };
    case "output-error":
      return failed;
    case "output-denied":
      return { title: title ?? `Denied ${name}` };
    // input-streaming, input-available and unknown states.
    default:
      return data.streaming === false ? failed : running;
  }
}

const ToolContext = createContext({ collapsible: true });

export type ToolProps = Omit<
  ComponentProps<typeof TraceCollapsible>,
  "open" | "defaultOpen" | "onOpenChange"
> & {
  /** False renders a plain line: no trigger and no content. */
  collapsible?: boolean;
  /** Open state until the reader toggles; their choice wins afterwards. */
  autoOpen?: boolean;
};

export function Tool({
  collapsible = true,
  autoOpen = false,
  className,
  ...props
}: ToolProps) {
  const [userChoice, setUserChoice] = useState<boolean>();

  return (
    <ToolContext.Provider value={{ collapsible }}>
      <TraceCollapsible
        data-slot="tool"
        className={cn("aie", className)}
        {...props}
        open={userChoice ?? autoOpen}
        onOpenChange={setUserChoice}
      />
    </ToolContext.Provider>
  );
}

export type ToolHeaderProps = Omit<ComponentProps<typeof TraceLine>, "title" | "status"> & {
  title: ReactNode;
  status?: ToolPresentation["status"] | undefined;
};

export function ToolHeader({ title, status, children, ...props }: ToolHeaderProps) {
  const { collapsible } = useContext(ToolContext);
  const line = (
    <TraceLine {...props} {...(status ? { status } : {})}>
      <TraceIcon>
        <TerminalIcon />
      </TraceIcon>
      <TraceTitle>{title}</TraceTitle>
      {children}
    </TraceLine>
  );
  return collapsible ? <TraceCollapsibleTrigger>{line}</TraceCollapsibleTrigger> : line;
}

export function ToolContent({
  className,
  ...props
}: ComponentProps<typeof TraceCollapsibleContent>) {
  const { collapsible } = useContext(ToolContext);
  if (!collapsible) return null;
  return <TraceCollapsibleContent className={cn("flex flex-col gap-2", className)} {...props} />;
}

type ToolCodeProps = {
  title: string;
  value: unknown;
  variant?: "default" | "destructive";
  className?: string | undefined;
};

/** One labelled, copyable block. Strings show as text, everything else as JSON. */
function ToolCode({ title, value, variant = "default", className }: ToolCodeProps) {
  const isText = typeof value === "string";
  const code = isText ? value : (JSON.stringify(value, null, 2) ?? "");
  const lines = useHighlightedCode(code, isText ? "text" : "json");

  return (
    <CodeBlock size="sm" variant={variant} className={className}>
      <CodeBlockHeader>
        <CodeBlockTitle>{title}</CodeBlockTitle>
        <CodeBlockActions>
          <CodeBlockCopyButton value={code} aria-label={`Copy ${title.toLowerCase()}`} />
        </CodeBlockActions>
      </CodeBlockHeader>
      <CodeBlockContent wrap className="max-h-64" aria-label={title}>
        {lines.map((line, index) => (
          <CodeBlockLine key={index}>{line}</CodeBlockLine>
        ))}
      </CodeBlockContent>
    </CodeBlock>
  );
}

export function ToolInput({ input, className }: { input: unknown; className?: string }) {
  if (input === undefined || input === null) return null;
  return <ToolCode title="Input" value={input} className={className} />;
}

export type ToolOutputProps = {
  output?: unknown;
  errorText?: string | undefined;
  className?: string | undefined;
};

/** The output block, then the error block. Renders nothing when there is neither. */
export function ToolOutput({ output, errorText, className }: ToolOutputProps) {
  return (
    <>
      {output === undefined || output === null ? null : (
        <ToolCode title="Output" value={output} className={className} />
      )}
      {errorText ? (
        <ToolCode title="Error" value={errorText} variant="destructive" className={className} />
      ) : null}
    </>
  );
}

export type ToolApprovalProps = {
  /** Echoed back as `approvalId`. */
  approvalId: string;
  title: string;
  description?: string | undefined;
  /** The tool that runs on approval. */
  toolName?: string | undefined;
  /** What it runs with, shown above the buttons. */
  input?: unknown;
  onEvent?: ((e: ElementEvent) => void) | undefined;
  className?: string | undefined;
};

/** Approve or deny a call. Both buttons disable after one press; key by `approvalId`. */
export function ToolApproval({
  approvalId,
  title,
  description,
  toolName,
  input,
  onEvent,
  className,
}: ToolApprovalProps) {
  const [pressed, setPressed] = useState(false);
  const resolve = (decision: "approved" | "rejected") => {
    setPressed(true);
    emit(onEvent, "aiux.approval.resolve", { approvalId, decision });
  };

  return (
    <Item
      data-slot="tool-approval"
      variant="outline"
      role="group"
      aria-label={title}
      className={cn("aie", className)}
    >
      <ItemMedia variant="icon" aria-hidden="true">
        <TerminalIcon />
      </ItemMedia>
      {/* Never clamp: the reader must see all of what they approve. */}
      <ItemContent className="min-w-48">
        <ItemTitle className="line-clamp-none wrap-anywhere">{title}</ItemTitle>
        {toolName ? (
          <ItemDescription className="line-clamp-none wrap-anywhere">
            Tool: {toolName}
          </ItemDescription>
        ) : null}
        {description ? (
          <ItemDescription className="line-clamp-none wrap-anywhere">
            {description}
          </ItemDescription>
        ) : null}
      </ItemContent>
      {/* A full-width row, so the buttons always follow it. */}
      <ToolInput input={input} className="min-w-0 basis-full" />
      <ItemActions className="ms-auto">
        <Button
          type="button"
          variant="outline"
          size="sm"
          disabled={pressed}
          onClick={() => resolve("rejected")}
        >
          Deny
        </Button>
        <Button type="button" size="sm" disabled={pressed} onClick={() => resolve("approved")}>
          Approve
        </Button>
      </ItemActions>
    </Item>
  );
}

/** A tool call drawn from data. */
export function ToolView({ data, onEvent, className }: ElementViewProps<ToolData>) {
  const { title, status } = getToolPresentation(data);

  if (data.state === "approval-requested") {
    const approvalId = data.approval?.id ?? data.id;
    return (
      <ToolApproval
        key={approvalId}
        approvalId={approvalId}
        title={title}
        description={data.approval?.description}
        toolName={data.name}
        input={data.input}
        onEvent={onEvent}
        className={className}
      />
    );
  }

  const hasResult = (data.output !== undefined && data.output !== null) || Boolean(data.errorText);

  // Keyed so the reader's open choice never carries over to another call.
  return (
    <Tool
      key={data.id}
      collapsible={hasResult}
      autoOpen={data.defaultOpen ?? false}
      className={className}
    >
      <ToolHeader title={title} status={status} />
      <ToolContent>
        <ToolInput input={data.input} />
        <ToolOutput output={data.output} errorText={data.errorText} />
      </ToolContent>
    </Tool>
  );
}
