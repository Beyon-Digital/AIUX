import type { ContextData } from "@beyond-digital/aiux-protocol-types/elements";
import type { ComponentProps } from "react";
import { Button } from "../components/ui/button.js";
import {
  HoverCard,
  HoverCardContent,
  HoverCardTrigger,
} from "../components/ui/hover-card.js";
import { Progress } from "../components/ui/progress.js";
import { cn } from "../lib/utils.js";
import type { ElementViewProps } from "./shared.js";

const compact = new Intl.NumberFormat("en-US", { notation: "compact", maximumFractionDigits: 1 });
const dollars = new Intl.NumberFormat("en-US", {
  style: "currency",
  currency: "USD",
  minimumFractionDigits: 2,
  maximumFractionDigits: 4,
});

export type ContextRow = { label: string; value: string };

export type ContextPresentation = {
  /** "N% context" for the trigger. */
  title: string;
  /** 0 to 100. */
  percent: number;
  used: string;
  max: string;
  /** Only the rows whose data is present. Zero counts are shown. */
  rows: ContextRow[];
};

/** Usage percentage, compact token counts and the optional detail rows. */
export function getContextPresentation(data: ContextData): ContextPresentation {
  const ratio = data.maxTokens > 0 ? (data.usedTokens / data.maxTokens) * 100 : 0;
  const percent = Math.min(100, Math.max(0, Math.round(ratio)));

  const rows: ContextRow[] = [];
  const counts: [string, number | undefined][] = [
    ["Input", data.inputTokens],
    ["Output", data.outputTokens],
    ["Reasoning", data.reasoningTokens],
    ["Cached", data.cachedTokens],
  ];
  for (const [label, value] of counts) {
    if (value !== undefined) rows.push({ label, value: compact.format(value) });
  }
  if (data.costUsd !== undefined) rows.push({ label: "Cost", value: dollars.format(data.costUsd) });

  return {
    title: `${percent}% context`,
    percent,
    used: compact.format(data.usedTokens),
    max: compact.format(data.maxTokens),
    rows,
  };
}

/** Root of the hover card. Opens on hover or keyboard focus of the trigger, with no delay. */
export function Context({ openDelay = 0, ...props }: ComponentProps<typeof HoverCard>) {
  return <HoverCard openDelay={openDelay} {...props} />;
}

/** The outline "N% context" button that opens the card. */
export function ContextTrigger({
  className,
  ...props
}: Omit<ComponentProps<typeof Button>, "asChild">) {
  return (
    <HoverCardTrigger asChild>
      <Button
        type="button"
        variant="outline"
        size="sm"
        data-slot="context-trigger"
        className={cn("aie", className)}
        {...props}
      />
    </HoverCardTrigger>
  );
}

export function ContextContent({ className, ...props }: ComponentProps<typeof HoverCardContent>) {
  return (
    <HoverCardContent
      data-slot="context-content"
      align="start"
      className={cn("aie flex flex-col gap-3", className)}
      {...props}
    />
  );
}

/** The usage button and its card: "Context", used / max, a meter and the detail rows. */
export function ContextView({ data, className }: ElementViewProps<ContextData>) {
  const { title, percent, used, max, rows } = getContextPresentation(data);

  return (
    <Context>
      <ContextTrigger className={className}>{title}</ContextTrigger>
      <ContextContent>
        <div className="flex items-baseline justify-between gap-4">
          <span className="font-medium">Context</span>
          <span className="text-muted-foreground tabular-nums">
            {used} / {max}
          </span>
        </div>
        <Progress value={percent} aria-label="Context used" />
        {rows.length > 0 ? (
          <dl className="flex flex-col gap-1.5">
            {rows.map((row) => (
              <div key={row.label} className="flex items-baseline justify-between gap-4">
                <dt className="text-muted-foreground">{row.label}</dt>
                <dd className="tabular-nums">{row.value}</dd>
              </div>
            ))}
          </dl>
        ) : null}
      </ContextContent>
    </Context>
  );
}
