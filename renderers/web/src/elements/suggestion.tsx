import type { SuggestionData } from "@beyond-digital/aiux-protocol-types/elements";
import {
  type ComponentProps,
  useCallback,
  useEffect,
  useLayoutEffect,
  useRef,
  useState,
} from "react";
import { Button } from "../components/ui/button.js";
import { cn } from "../lib/utils.js";
import { emit, type ElementViewProps } from "./shared.js";

/** Edge fade: 12% of the row, capped at 40px. */
const FADE = "min(12%, 40px)";

type Edges = { start: boolean; end: boolean };

/** A horizontal row of suggestion buttons. Fades only the edges that hide more content. */
export function Suggestions({ className, children, ...props }: ComponentProps<"div">) {
  const ref = useRef<HTMLDivElement>(null);
  const [edges, setEdges] = useState<Edges>({ start: false, end: false });

  // Bails out when unchanged, so measuring after every render cannot loop.
  const measure = useCallback(() => {
    const el = ref.current;
    if (!el) return;
    const start = el.scrollLeft > 1;
    const end = el.scrollLeft < el.scrollWidth - el.clientWidth - 1;
    setEdges((prev) => (prev.start === start && prev.end === end ? prev : { start, end }));
  }, []);

  // Content may change width without a resize, so measure after every render.
  useLayoutEffect(() => {
    measure();
  });

  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    el.addEventListener("scroll", measure, { passive: true });
    const observer = typeof ResizeObserver === "undefined" ? undefined : new ResizeObserver(measure);
    observer?.observe(el);
    return () => {
      el.removeEventListener("scroll", measure);
      observer?.disconnect();
    };
  }, [measure]);

  const from = edges.start ? `transparent 0, black ${FADE}` : "black 0";
  const to = edges.end ? `black calc(100% - ${FADE}), transparent 100%` : "black 100%";
  const mask = edges.start || edges.end ? `linear-gradient(to right, ${from}, ${to})` : undefined;

  return (
    <div
      ref={ref}
      data-slot="suggestions"
      data-fade-start={String(edges.start)}
      data-fade-end={String(edges.end)}
      role="group"
      aria-label="Suggestions"
      className={cn(
        "aie flex w-full min-w-0 gap-2 overflow-x-auto py-1 [scrollbar-width:none] [&::-webkit-scrollbar]:hidden",
        className,
      )}
      style={mask ? { maskImage: mask, WebkitMaskImage: mask } : undefined}
      {...props}
    >
      {children}
    </div>
  );
}

/** One suggestion. Buttons keep their width so the row scrolls instead of squeezing. */
export function Suggestion({ className, ...props }: ComponentProps<typeof Button>) {
  return (
    <Button
      type="button"
      variant="outline"
      size="sm"
      data-slot="suggestion"
      className={cn("shrink-0", className)}
      {...props}
    />
  );
}

/** Suggestions drawn from data. Press emits the prompt, or the label when there is no prompt. */
export function SuggestionView({ data, onEvent, className }: ElementViewProps<SuggestionData>) {
  if (data.suggestions.length === 0) return null;

  return (
    <Suggestions className={className}>
      {data.suggestions.map((item) => (
        <Suggestion
          key={item.id}
          onClick={() =>
            emit(onEvent, "aiux.suggestion.select", {
              suggestionId: item.id,
              prompt: item.prompt ?? item.label,
            })
          }
        >
          {item.label}
        </Suggestion>
      ))}
    </Suggestions>
  );
}
