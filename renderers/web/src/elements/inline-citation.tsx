import type {
  InlineCitationData,
  SourceData,
} from "@beyond-digital/aiux-protocol-types/elements";
import { ArrowUpRightIcon } from "lucide-react";
import type { ComponentProps } from "react";
import { Button } from "../components/ui/button.js";
import { Popover, PopoverContent, PopoverTrigger } from "../components/ui/popover.js";
import { cn } from "../lib/utils.js";
import { emit, hostName, sourceName, type ElementViewProps } from "./shared.js";

/**
 * "host" or "host +N" for the trigger, with the title standing in for a source
 * without a URL; absent when there is nothing to cite.
 */
export function getInlineCitationPresentation(data: InlineCitationData): { label?: string } {
  const [first, ...rest] = data.sources;
  if (!first) return {};
  const name = sourceName(first);
  return { label: rest.length > 0 ? `${name} +${rest.length}` : name };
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

/** A sentence and its citation, inline. */
export function InlineCitation({ className, ...props }: ComponentProps<"span">) {
  return (
    <span
      data-slot="inline-citation"
      className={cn("aie text-sm leading-relaxed wrap-anywhere", className)}
      {...props}
    />
  );
}

export function InlineCitationText(props: ComponentProps<"span">) {
  return <span data-slot="inline-citation-text" {...props} />;
}

/** The popover behind one citation button. */
export function InlineCitationCard(props: ComponentProps<typeof Popover>) {
  return <Popover {...props} />;
}

export function InlineCitationTrigger({
  className,
  ...props
}: Omit<ComponentProps<typeof Button>, "asChild">) {
  return (
    <PopoverTrigger asChild>
      <Button
        type="button"
        variant="secondary"
        size="xs"
        data-slot="inline-citation-trigger"
        className={cn("aie mx-1 max-w-full align-middle", className)}
        {...props}
      />
    </PopoverTrigger>
  );
}

export function InlineCitationContent({
  className,
  ...props
}: ComponentProps<typeof PopoverContent>) {
  return (
    <PopoverContent
      data-slot="inline-citation-content"
      align="start"
      aria-label="Sources"
      className={cn(
        "max-h-(--radix-popover-content-available-height) w-72 gap-3 overflow-y-auto p-3",
        className,
      )}
      {...props}
    />
  );
}

export type InlineCitationSourceProps = Omit<ComponentProps<"div">, "children"> & {
  source: SourceData;
  /** The reader followed the link. */
  onOpen?: (() => void) | undefined;
};

/** One source: linked title, host and quote. */
export function InlineCitationSource({
  source,
  onOpen,
  className,
  ...props
}: InlineCitationSourceProps) {
  const host = hostName(source.url);
  const title = source.title || sourceName(source);

  return (
    <div
      data-slot="inline-citation-source"
      className={cn("flex min-w-0 flex-col gap-1", className)}
      {...props}
    >
      <a
        href={webHref(source.url)}
        target="_blank"
        rel="noreferrer noopener"
        aria-label={`${title}, opens in a new tab`}
        onClick={onOpen}
        className="flex min-w-0 items-start gap-2 rounded-sm font-medium underline-offset-4 hover:underline pointer-coarse:min-h-11"
      >
        <span className="min-w-0 flex-1 wrap-anywhere">{title}</span>
        <ArrowUpRightIcon aria-hidden="true" className="size-4 shrink-0" />
      </a>
      {host ? (
        <span className="text-xs wrap-anywhere text-muted-foreground">{host}</span>
      ) : null}
      {source.quote ? (
        <blockquote className="border-s-2 ps-3 wrap-anywhere text-muted-foreground">
          {source.quote}
        </blockquote>
      ) : null}
    </div>
  );
}

/** A cited sentence drawn from data. */
export function InlineCitationView({
  data,
  onEvent,
  className,
}: ElementViewProps<InlineCitationData>) {
  const { label } = getInlineCitationPresentation(data);
  if (!data.text && label === undefined) return null;

  return (
    <InlineCitation className={className}>
      {data.text ? <InlineCitationText>{data.text}</InlineCitationText> : null}
      {label === undefined ? null : (
        <InlineCitationCard>
          <InlineCitationTrigger>
            <span className="truncate">{label}</span>
          </InlineCitationTrigger>
          <InlineCitationContent>
            {data.sources.map((source) => (
              <InlineCitationSource
                key={source.id}
                source={source}
                onOpen={() =>
                  emit(onEvent, "aiux.citation.open", { sourceId: source.id, url: source.url })
                }
              />
            ))}
          </InlineCitationContent>
        </InlineCitationCard>
      )}
    </InlineCitation>
  );
}
