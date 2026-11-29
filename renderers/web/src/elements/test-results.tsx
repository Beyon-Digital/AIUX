import type {
  TestCaseData,
  TestResultsData,
} from "@beyond-digital/aiux-protocol-types/elements";
import {
  CheckIcon,
  CircleCheckIcon,
  CircleDashedIcon,
  CircleXIcon,
  XIcon,
} from "lucide-react";
import { useState, type ComponentProps, type ReactNode } from "react";
import {
  CodeBlock,
  CodeBlockContent,
} from "../components/ui/code-block.js";
import { Spinner } from "../components/ui/spinner.js";
import {
  TraceCollapsible,
  TraceCollapsibleContent,
  TraceCollapsibleTrigger,
  TraceDescription,
  TraceIcon,
  TraceLine,
  TraceTitle,
} from "../components/ui/trace.js";
import { cn } from "../lib/utils.js";
import { formatDuration, type ElementViewProps } from "./shared.js";

export type TestResultsPresentation = {
  title: string;
  status?: "running" | "error";
};

/** "Ran N tests, M failed", with ", K skipped" when any test is skipped. */
export function getTestResultsPresentation(data: TestResultsData): TestResultsPresentation {
  const tests = data.suites.flatMap((suite) => suite.tests);
  const failed = tests.filter((test) => test.status === "failed").length;
  const skipped = tests.filter((test) => test.status === "skipped").length;
  const running = tests.some((test) => test.status === "running");

  let title = `Ran ${tests.length} tests, ${failed} failed`;
  if (skipped > 0) title += `, ${skipped} skipped`;

  const status = failed > 0 ? "error" : running ? "running" : undefined;
  return { title, ...(status ? { status } : {}) };
}

/** "842 ms" below a second, then "48s" or "1m 5s". */
export function formatTestDuration(ms: number): string {
  return ms < 1000 ? `${Math.round(ms)} ms` : formatDuration(ms);
}

function countFailed(tests: TestCaseData[]): number {
  return tests.filter((test) => test.status === "failed").length;
}

export type TestResultsProps = Omit<
  ComponentProps<typeof TraceCollapsible>,
  "open" | "defaultOpen" | "onOpenChange"
> & {
  /** Open state until the reader toggles; their choice wins afterwards. */
  autoOpen?: boolean;
};

export function TestResults({ autoOpen = false, className, ...props }: TestResultsProps) {
  const [userChoice, setUserChoice] = useState<boolean>();

  return (
    <TraceCollapsible
      data-slot="test-results"
      className={cn("aie", className)}
      {...props}
      open={userChoice ?? autoOpen}
      onOpenChange={setUserChoice}
    />
  );
}

function ResultsLine({
  title,
  status,
  duration,
}: {
  title: ReactNode;
  status?: TestResultsPresentation["status"] | undefined;
  duration?: ReactNode;
}) {
  return (
    <TraceLine {...(status ? { status } : {})}>
      <TraceIcon>
        {status === "running" ? (
          <Spinner />
        ) : status === "error" ? (
          <CircleXIcon />
        ) : (
          <CircleCheckIcon />
        )}
      </TraceIcon>
      <TraceTitle>{title}</TraceTitle>
      {duration}
    </TraceLine>
  );
}

export type TestResultsHeaderProps = {
  title: string;
  status?: TestResultsPresentation["status"] | undefined;
  /** Total duration, shown after the title. */
  durationMs?: number | undefined;
};

export function TestResultsHeader({ title, status, durationMs }: TestResultsHeaderProps) {
  return (
    <TraceCollapsibleTrigger>
      <ResultsLine
        title={title}
        status={status}
        duration={
          durationMs !== undefined ? (
            <TraceDescription>{formatTestDuration(durationMs)}</TraceDescription>
          ) : null
        }
      />
    </TraceCollapsibleTrigger>
  );
}

export function TestResultsContent({ className, ...props }: ComponentProps<typeof TraceCollapsibleContent>) {
  return <TraceCollapsibleContent className={cn("flex flex-col gap-2", className)} {...props} />;
}

function testStatusOf(test: TestCaseData): "error" | "running" | "pending" | undefined {
  switch (test.status) {
    case "failed":
      return "error";
    case "running":
      return "running";
    case "skipped":
      return "pending";
    default:
      return undefined;
  }
}

function TestIcon({ status }: { status: TestCaseData["status"] }) {
  switch (status) {
    case "failed":
      return <XIcon />;
    case "skipped":
      return <CircleDashedIcon />;
    case "running":
      return <Spinner />;
    default:
      return <CheckIcon />;
  }
}

export type TestProps = {
  test: TestCaseData;
  className?: string | undefined;
};

/** One test. A failed test with an error expands to a destructive block. */
export function Test({ test, className }: TestProps) {
  const [userChoice, setUserChoice] = useState<boolean>();
  const status = testStatusOf(test);
  const line = (
    <TraceLine {...(status ? { status } : {})}>
      <TraceIcon>
        <TestIcon status={test.status} />
      </TraceIcon>
      <TraceTitle>{test.name}</TraceTitle>
      {test.durationMs !== undefined ? (
        <TraceDescription>{formatTestDuration(test.durationMs)}</TraceDescription>
      ) : null}
    </TraceLine>
  );

  const error = test.status === "failed" ? (test.errorStack ?? test.errorMessage) : undefined;
  if (error === undefined) {
    return (
      <div data-slot="test" className={className}>
        {line}
      </div>
    );
  }

  return (
    <TraceCollapsible
      data-slot="test"
      className={className}
      open={userChoice ?? false}
      onOpenChange={setUserChoice}
    >
      <TraceCollapsibleTrigger>{line}</TraceCollapsibleTrigger>
      <TraceCollapsibleContent>
        <CodeBlock size="sm" variant="destructive">
          <CodeBlockContent wrap className="max-h-64" aria-label="Error">
            {error}
          </CodeBlockContent>
        </CodeBlock>
      </TraceCollapsibleContent>
    </TraceCollapsible>
  );
}

export type TestSuiteProps = {
  suite: TestResultsData["suites"][number];
  className?: string | undefined;
};

/** A file of tests. Open when any test in it failed; the reader's choice wins afterwards. */
export function TestSuite({ suite, className }: TestSuiteProps) {
  const [userChoice, setUserChoice] = useState<boolean>();
  const failed = countFailed(suite.tests);

  return (
    <TraceCollapsible
      data-slot="test-suite"
      className={className}
      open={userChoice ?? failed > 0}
      onOpenChange={setUserChoice}
    >
      <TraceCollapsibleTrigger>
        <TraceLine {...(failed > 0 ? { status: "error" as const } : {})}>
          <TraceTitle>{`${suite.name}, ${suite.tests.length} tests, ${failed} failed`}</TraceTitle>
        </TraceLine>
      </TraceCollapsibleTrigger>
      <TraceCollapsibleContent className="flex flex-col gap-2">
        {suite.tests.map((test, index) => (
          <Test key={`${index}-${test.name}`} test={test} />
        ))}
      </TraceCollapsibleContent>
    </TraceCollapsible>
  );
}

/** Test run summary; closed by default. A run with no suites is a plain line. */
export function TestResultsView({ data, className }: ElementViewProps<TestResultsData>) {
  const { title, status } = getTestResultsPresentation(data);

  if (data.suites.length === 0) {
    return (
      <div data-slot="test-results" className={cn("aie", className)}>
        <ResultsLine title={title} status={status} />
      </div>
    );
  }

  return (
    <TestResults autoOpen={data.defaultOpen ?? false} className={className}>
      <TestResultsHeader title={title} status={status} durationMs={data.durationMs} />
      <TestResultsContent>
        {data.suites.map((suite, index) => (
          <TestSuite key={`${index}-${suite.name}`} suite={suite} />
        ))}
      </TestResultsContent>
    </TestResults>
  );
}
