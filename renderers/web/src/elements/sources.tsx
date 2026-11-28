import type { SourceData, SourcesData } from "@beyond-digital/aiux-protocol-types/elements";
import { ArrowUpRightIcon, GlobeIcon } from "lucide-react";
import { useState, type ComponentProps } from "react";
import {
  TraceCollapsible,
  TraceCollapsibleContent,
  TraceCollapsibleTrigger,
  TraceIcon,
  TraceLine,
  TraceTitle,
} from "../components/ui/trace.js";
import { cn } from "../lib/utils.js";
import { emit, hostName, type ElementEvent, type ElementViewProps } from "./shared.js";

/** One row per URL: the first source with a given URL wins. Sources without one are kept. */
export function uniqueSources(sources: SourceData[]): SourceData[] {
  const seen = new Set<string>();
  return sources.filter((source) => {
    const key = source.url || `id:${source.id}`;
    if (seen.has(key)) return false;
    seen.add(key);
    return true;
  });
}

/** "Used 1 source" or "Used N sources". */
export function getSourcesTitle(count: number): string {
  return `Used ${count} ${count === 1 ? "source" : "sources"}`;
}

/** Only http and https links become `href`s. Anything else stays inert. */
function webHref(url: string): string | undefined {
  try {
    const { protocol } = new URL(url);
    return protocol === "http:" || protocol === "https:" ? url : undefined;
  } catch {
    return undefined;
  }
}

export type SourcesProps = Omit<
  ComponentProps<typeof TraceCollapsible>,
  "open" | "defaultOpen" | "onOpenChange"
> & {
  /** Closed until the reader toggles; their choice wins afterwards. */
  autoOpen?: boolean | undefined;
};

export function Sources({ autoOpen = false, className, ...props }: SourcesProps) {
  const [userChoice, setUserChoice] = useState<boolean>();

  return (
    <TraceCollapsible
      data-slot="sources"
      className={cn("aie", className)}
      {...props}
      open={userChoice ?? autoOpen}
      onOpenChange={setUserChoice}
    />
  );
}

export type SourcesTriggerProps = {
  /** Number of sources the trigger counts. */
  count: number;
  className?: string | undefined;
};

export function SourcesTrigger({ count, className }: SourcesTriggerProps) {
  return (
    <TraceCollapsibleTrigger className={className}>
      <TraceLine>
        <TraceIcon>
          <GlobeIcon />
        </TraceIcon>
        <TraceTitle>{getSourcesTitle(count)}</TraceTitle>
      </TraceLine>
    </TraceCollapsibleTrigger>
  );
}

export function SourcesContent({
  className,
  ...props
}: ComponentProps<typeof TraceCollapsibleContent>) {
  return (
    <TraceCollapsibleContent className={cn("flex flex-col gap-1", className)} {...props} />
  );
}

export type SourceProps = Omit<ComponentProps<"a">, "href" | "children"> & {
  source: SourceData;
  /** Emits `aiux.citation.open`. */
  onEvent?: ((e: ElementEvent) => void) | undefined;
};

/** One source row. Opens its URL in a new tab. */
export function Source({ source, onEvent, className, ...props }: SourceProps) {
  const title = source.title ? source.title : hostName(source.url);

  return (
    <a
      data-slot="source"
      href={webHref(source.url)}
      target="_blank"
      rel="noreferrer noopener"
      aria-label={`${title}, opens in a new tab`}
      onClick={() => emit(onEvent, "aiux.citation.open", { sourceId: source.id, url: source.url })}
      className={cn(
        "flex min-h-9 w-full min-w-0 items-center gap-2 rounded-md text-sm text-muted-foreground outline-none transition-colors hover:bg-muted hover:text-foreground focus-visible:ring-3 focus-visible:ring-ring/50 pointer-coarse:min-h-11",
        className,
      )}
      {...props}
    >
      <TraceIcon>
        <GlobeIcon />
      </TraceIcon>
      <span className="min-w-0 flex-1 truncate">{title}</span>
      <ArrowUpRightIcon aria-hidden="true" className="size-4 shrink-0" />
    </a>
  );
}

/** Sources drawn from data. Renders nothing when there are none. */
export function SourcesView({
  data,
  onEvent,
  className,
}: ElementViewProps<SourcesData>) {
  const sources = uniqueSources(data.sources);
  if (sources.length === 0) return null;

  return (
    <Sources autoOpen={data.defaultOpen} className={className}>
      <SourcesTrigger count={sources.length} />
      <SourcesContent>
        {sources.map((source) => (
          <Source key={source.url || source.id} source={source} onEvent={onEvent} />
        ))}
      </SourcesContent>
    </Sources>
  );
}
