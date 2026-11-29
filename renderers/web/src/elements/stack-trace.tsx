import type {
  StackFrameData,
  StackTraceData,
} from "@beyond-digital/aiux-protocol-types/elements";
import { CircleXIcon } from "lucide-react";
import { useState, type ComponentProps, type ReactNode } from "react";
import { Button } from "../components/ui/button.js";
import { CodeBlockCopyButton } from "../components/ui/code-block.js";
import {
  TraceCollapsible,
  TraceCollapsibleContent,
  TraceCollapsibleTrigger,
  TraceIcon,
  TraceLine,
  TraceTitle,
} from "../components/ui/trace.js";
import { cn } from "../lib/utils.js";
import { emit, type ElementEvent, type ElementViewProps } from "./shared.js";

export type StackTracePresentation = {
  title: string;
  status: "error";
};

/** `TypeError: message`, or just the message when the error has no type. */
function summaryOf(data: StackTraceData): string {
  return data.errorType ? `${data.errorType}: ${data.message}` : data.message;
}

/** `file:line:column`, or undefined when the frame has no file. */
function frameLocation(frame: StackFrameData): string | undefined {
  if (!frame.file) return undefined;
  const parts = [frame.file];
  if (frame.line !== undefined) parts.push(String(frame.line));
  if (frame.column !== undefined) parts.push(String(frame.column));
  return parts.join(":");
}

/** Plain-text trace used for copying when the data carries no raw text. */
export function formatStackTrace(data: StackTraceData): string {
  const lines = [summaryOf(data)];
  for (const frame of data.frames) {
    const name = frame.functionName ?? "<anonymous>";
    const location = frameLocation(frame);
    lines.push(location ? `    at ${name} (${location})` : `    at ${name}`);
  }
  return lines.join("\n");
}

export function getStackTracePresentation(data: StackTraceData): StackTracePresentation {
  return { title: `Failed: ${summaryOf(data)}`, status: "error" };
}

export type StackTraceProps = Omit<
  ComponentProps<typeof TraceCollapsible>,
  "open" | "defaultOpen" | "onOpenChange"
> & {
  /** Open state until the reader toggles; their choice wins afterwards. */
  autoOpen?: boolean;
};

export function StackTrace({ autoOpen = false, className, ...props }: StackTraceProps) {
  const [userChoice, setUserChoice] = useState<boolean>();

  return (
    <TraceCollapsible
      data-slot="stack-trace"
      className={cn("aie", className)}
      {...props}
      open={userChoice ?? autoOpen}
      onOpenChange={setUserChoice}
    />
  );
}

export type StackTraceHeaderProps = {
  title: string;
  /** Text the copy button puts on the clipboard. */
  copyText: string;
};

export function StackTraceHeader({ title, copyText }: StackTraceHeaderProps) {
  return (
    <div data-slot="stack-trace-header" className="flex min-w-0 items-center gap-1">
      <TraceCollapsibleTrigger>
        <TraceLine status="error">
          <TraceIcon>
            <CircleXIcon />
          </TraceIcon>
          <TraceTitle>{title}</TraceTitle>
        </TraceLine>
      </TraceCollapsibleTrigger>
      <CodeBlockCopyButton value={copyText} aria-label="Copy stack trace" />
    </div>
  );
}

export function StackTraceContent({ className, ...props }: ComponentProps<typeof TraceCollapsibleContent>) {
  return <TraceCollapsibleContent className={cn("flex flex-col gap-2", className)} {...props} />;
}

/** The full error text, not truncated. */
export function StackTraceMessage({ data }: { data: Pick<StackTraceData, "errorType" | "message"> }) {
  return (
    <p data-slot="stack-trace-message" className="font-medium break-words whitespace-pre-wrap text-foreground">
      {data.errorType ? `${data.errorType}: ${data.message}` : data.message}
    </p>
  );
}

export type StackTraceFramesProps = {
  frames: StackFrameData[];
  onEvent?: ((e: ElementEvent) => void) | undefined;
  className?: string | undefined;
};

/** Frames in monospace. Internal frames are dimmed; a file reference opens the frame. */
export function StackTraceFrames({ frames, onEvent, className }: StackTraceFramesProps) {
  if (frames.length === 0) return null;

  return (
    <ol
      data-slot="stack-trace-frames"
      aria-label="Stack frames"
      className={cn("flex flex-col gap-1 rounded-md bg-muted p-2 font-mono text-xs", className)}
    >
      {frames.map((frame, index) => {
        const location = frameLocation(frame);
        return (
          <li
            key={index}
            data-slot="stack-frame"
            data-internal={frame.internal || undefined}
            className={cn(
              "flex min-w-0 flex-wrap items-baseline gap-x-2 break-all",
              frame.internal && "opacity-60",
            )}
          >
            <span>{frame.functionName ?? "<anonymous>"}</span>
            {location ? (
              <Button
                type="button"
                variant="link"
                size="xs"
                className="h-auto p-0 font-mono text-xs break-all whitespace-normal"
                onClick={() =>
                  emit(onEvent, "aiux.stacktrace.openFrame", {
                    file: frame.file,
                    ...(frame.line !== undefined ? { line: frame.line } : {}),
                    ...(frame.column !== undefined ? { column: frame.column } : {}),
                  })
                }
              >
                {location}
              </Button>
            ) : null}
          </li>
        );
      })}
    </ol>
  );
}

/** An error with its message and frames, closed by default. */
export function StackTraceView({ data, onEvent, className }: ElementViewProps<StackTraceData>) {
  const { title } = getStackTracePresentation(data);
  const children: ReactNode = (
    <>
      <StackTraceMessage data={data} />
      <StackTraceFrames frames={data.frames} onEvent={onEvent} />
    </>
  );

  return (
    <StackTrace autoOpen={data.defaultOpen ?? false} className={className}>
      <StackTraceHeader title={title} copyText={data.raw ?? formatStackTrace(data)} />
      <StackTraceContent>{children}</StackTraceContent>
    </StackTrace>
  );
}
