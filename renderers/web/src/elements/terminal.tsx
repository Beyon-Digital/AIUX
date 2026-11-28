import type { TerminalData } from "@beyond-digital/aiux-protocol-types/elements";
import { TerminalIcon, Trash2Icon } from "lucide-react";
import { useEffect, useRef, useState, type ComponentProps, type ReactNode } from "react";
import { Button } from "../components/ui/button.js";
import {
  CodeBlock,
  CodeBlockContent,
  CodeBlockCopyButton,
  CodeBlockLine,
} from "../components/ui/code-block.js";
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
import { emit, type ElementViewProps } from "./shared.js";

export type TerminalPresentation = {
  title: string;
  /** Absent once the command has finished successfully. */
  status?: "running" | "error";
};

/** Title and trace status for a command. Non-zero exit codes are errors. */
export function getTerminalPresentation(data: TerminalData): TerminalPresentation {
  const command = data.command ?? "command";
  const { exitCode } = data;

  if (data.status === "running") {
    return { title: `Running ${command}`, status: "running" };
  }
  if ((exitCode !== undefined && exitCode !== 0) || data.status === "error") {
    const title =
      exitCode !== undefined && exitCode !== 0
        ? `${command} exited with code ${exitCode}`
        : `${command} failed`;
    return { title, status: "error" };
  }
  return { title: `Ran ${command}` };
}

/** Removes SGR and other CSI sequences so copied output is plain text. */
function stripAnsi(text: string): string {
  return text.replace(/\u001b\[[0-9;?]*[ -/]*[@-~]/g, "");
}

export type TerminalProps = Omit<
  ComponentProps<typeof TraceCollapsible>,
  "open" | "defaultOpen" | "onOpenChange"
> & {
  /** Open state until the reader toggles; their choice wins afterwards. */
  autoOpen?: boolean;
};

export function Terminal({ autoOpen = false, className, ...props }: TerminalProps) {
  const [userChoice, setUserChoice] = useState<boolean>();

  return (
    <TraceCollapsible
      data-slot="terminal"
      className={cn("aie", className)}
      {...props}
      open={userChoice ?? autoOpen}
      onOpenChange={setUserChoice}
    />
  );
}

export type TerminalHeaderProps = {
  title: ReactNode;
  status?: TerminalPresentation["status"] | undefined;
  /** Buttons placed beside the trigger, not inside it. */
  children?: ReactNode;
};

export function TerminalHeader({ title, status, children }: TerminalHeaderProps) {
  return (
    <div data-slot="terminal-header" className="flex min-w-0 items-center gap-1">
      <TraceCollapsibleTrigger>
        <TraceLine {...(status ? { status } : {})}>
          <TraceIcon>
            <TerminalIcon />
          </TraceIcon>
          <TraceTitle>{title}</TraceTitle>
        </TraceLine>
      </TraceCollapsibleTrigger>
      {children}
    </div>
  );
}

export function TerminalContent({ className, ...props }: ComponentProps<typeof TraceCollapsibleContent>) {
  return <TraceCollapsibleContent className={cn("flex flex-col gap-2", className)} {...props} />;
}

export type TerminalOutputProps = {
  output: string;
  status: TerminalData["status"];
  className?: string | undefined;
};

/** ANSI output in a wrapping, copy-ready block that follows the end while running. */
export function TerminalOutput({ output, status, className }: TerminalOutputProps) {
  const preRef = useRef<HTMLPreElement>(null);
  const lines = useHighlightedCode(output, "ansi");

  useEffect(() => {
    const pre = preRef.current;
    if (status === "running" && pre) {
      pre.scrollTop = pre.scrollHeight;
    }
  }, [output, status]);

  return (
    <CodeBlock size="sm" className={className}>
      <CodeBlockContent ref={preRef} wrap className="max-h-64" aria-label="Output">
        {lines.map((line, index) => (
          <CodeBlockLine key={index}>{line}</CodeBlockLine>
        ))}
      </CodeBlockContent>
    </CodeBlock>
  );
}

/** A command and its output. Opens once output arrives; the reader's choice wins afterwards. */
export function TerminalView({ data, onEvent, className }: ElementViewProps<TerminalData>) {
  const { title, status } = getTerminalPresentation(data);
  const hasOutput = data.output.length > 0;

  return (
    <Terminal autoOpen={data.defaultOpen ?? hasOutput} className={className}>
      <TerminalHeader title={title} status={status}>
        <CodeBlockCopyButton
          value={stripAnsi(data.output)}
          disabled={!hasOutput}
          aria-label="Copy output"
        />
        <Button
          type="button"
          variant="ghost"
          size="icon-xs"
          aria-label="Clear output"
          onClick={() => emit(onEvent, "aiux.terminal.clear")}
        >
          <Trash2Icon />
        </Button>
      </TerminalHeader>
      <TerminalContent>
        {hasOutput ? <TerminalOutput output={data.output} status={data.status} /> : null}
      </TerminalContent>
    </Terminal>
  );
}
