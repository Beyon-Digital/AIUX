import { createContext, memo, useContext } from "react";
import ReactMarkdown from "react-markdown";
import remarkGfm from "remark-gfm";
import { AiuxRenderContext } from "./context.js";
import { AIUX_ACTIONS } from "./types.js";
import { safeUrl } from "./urls.js";

export { safeImageSrc, safeUrl } from "./urls.js";

/**
 * Safe markdown rendering (docs/PLAN.md §23): markdown parses to an AST which
 * is rendered as React elements — no `dangerouslySetInnerHTML` anywhere, and
 * raw HTML embedded in the source is never executed (react-markdown drops it
 * by default; we additionally keep `skipHtml` explicit).
 */

type LinkTarget = { messageId: string; partId: string };

const TargetContext = createContext<LinkTarget | undefined>(undefined);
/** True inside a link, where another control cannot nest. */
const InLinkContext = createContext(false);

/** Images are never loaded: the alt text is a link that only emits `aiux.link.open`. */
function MarkdownImage({ src, alt }: React.ComponentProps<"img">) {
  const onAction = useContext(AiuxRenderContext)?.onAction;
  const target = useContext(TargetContext);
  const inLink = useContext(InLinkContext);
  const label = alt?.trim() || "Image";

  if (inLink || typeof src !== "string" || !src) return <span>{label}</span>;
  return (
    <button
      type="button"
      role="link"
      className="aiux-btn aiux-btn--ghost"
      onClick={() =>
        onAction?.({
          id: AIUX_ACTIONS.linkOpen,
          payload: { url: src, ...target },
        })
      }
    >
      {label}
    </button>
  );
}

const COMPONENTS = {
  img: MarkdownImage,
  a: ({ href, children, ...rest }: React.ComponentProps<"a">) => {
    const safe = href ? safeUrl(href) : "";
    if (!safe) {
      // Untrusted scheme — render the label as plain text, never a link.
      return <span>{children}</span>;
    }
    const external = /^https?:/i.test(safe);
    return (
      <a
        href={safe}
        {...(external ? { target: "_blank", rel: "noopener noreferrer" } : {})}
        {...rest}
      >
        <InLinkContext.Provider value>{children}</InLinkContext.Provider>
      </a>
    );
  },
};

/** Protocol-safe markdown → React elements. Memoized on source text. */
export const AiuxMarkdown = memo(function AiuxMarkdown({
  source,
  target,
}: {
  source: string;
  /** The message part the markdown belongs to, added to its events. */
  target?: LinkTarget | undefined;
}) {
  return (
    <TargetContext.Provider value={target}>
      <ReactMarkdown
        remarkPlugins={[remarkGfm]}
        skipHtml
        urlTransform={safeUrl}
        components={COMPONENTS}
      >
        {source}
      </ReactMarkdown>
    </TargetContext.Provider>
  );
});
