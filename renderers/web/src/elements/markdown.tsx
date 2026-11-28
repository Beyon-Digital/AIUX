import type { SourceData } from "@beyond-digital/aiux-protocol-types/elements";
import {
  createContext,
  isValidElement,
  useContext,
  useMemo,
  type ComponentProps,
  type ReactNode,
} from "react";
import {
  defaultRehypePlugins,
  Streamdown,
  type Components,
  type StreamdownProps,
} from "streamdown";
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
import { useHighlightedCode } from "../hooks/use-highlighted-code.js";
import { cn } from "../lib/utils.js";
import { emit, hostName, type ElementEvent } from "./shared.js";

const CITE = "aiux-cite:";
const SCHEMES = new Set(["http", "https", "mailto", "tel", "aiux-cite", "streamdown"]);

/** Relative URLs and the schemes above pass; everything else is dropped. */
function safeUrl(url: string): string {
  const scheme = /^\s*([a-z][a-z0-9+.-]*):/i.exec(url)?.[1]?.toLowerCase();
  return !scheme || SCHEMES.has(scheme) ? url : "";
}

export type CitationRenderProps = {
  source: SourceData;
  /** The link text from the markdown. */
  children: ReactNode;
  /** Emits `aiux.citation.open`. */
  onOpen: () => void;
};

export type ResponseProps = {
  /** Markdown. */
  children: string;
  /** Text is still arriving: repair unfinished syntax and show a caret. */
  streaming?: boolean | undefined;
  /** Targets of `aiux-cite:<id>` links. */
  sources?: SourceData[] | undefined;
  /** Replaces the default inline citation badge. */
  renderCitation?: ((props: CitationRenderProps) => ReactNode) | undefined;
  onEvent?: ((e: ElementEvent) => void) | undefined;
  className?: string | undefined;
};

type ResponseContextValue = Pick<ResponseProps, "sources" | "renderCitation" | "onEvent">;

const ResponseContext = createContext<ResponseContextValue>({});

function Citation({ id, children }: { id: string; children: ReactNode }) {
  const { sources, renderCitation, onEvent } = useContext(ResponseContext);
  const source = sources?.find((s) => s.id === id);
  if (!source) return <span>{children}</span>;

  const onOpen = () =>
    emit(onEvent, "aiux.citation.open", { sourceId: source.id, url: source.url });
  if (renderCitation) return <>{renderCitation({ source, children, onOpen })}</>;

  const title = source.title ?? hostName(source.url);
  return (
    <Badge asChild variant="secondary" className="mx-0.5 align-middle">
      <a
        href={safeUrl(source.url) || undefined}
        target="_blank"
        rel="noreferrer noopener"
        aria-label={`Source: ${title}, opens in a new tab`}
        onClick={onOpen}
      >
        {children || hostName(source.url)}
      </a>
    </Badge>
  );
}

/** A malformed escape must not take the message down. */
function decodeId(id: string): string {
  try {
    return decodeURIComponent(id);
  } catch {
    return id;
  }
}

function ResponseLink({ href, children }: ComponentProps<"a">) {
  const { onEvent } = useContext(ResponseContext);
  const linkClass = "font-medium wrap-anywhere text-primary underline underline-offset-4";

  if (href?.startsWith(CITE)) {
    return <Citation id={decodeId(href.slice(CITE.length))}>{children}</Citation>;
  }
  // Blocked URLs and links still being streamed read as plain text.
  if (!href || href.startsWith("streamdown:")) return <span>{children}</span>;
  // Footnotes and other in-page anchors stay in the document.
  if (href.startsWith("#")) {
    return (
      <a href={href} className={linkClass}>
        {children}
      </a>
    );
  }
  return (
    <a
      href={href}
      target="_blank"
      rel="noreferrer noopener"
      className={linkClass}
      onClick={() => emit(onEvent, "aiux.link.open", { url: href })}
    >
      {children}
    </a>
  );
}

function textOf(node: ReactNode): string {
  if (typeof node === "string") return node;
  if (Array.isArray(node)) return node.map(textOf).join("");
  if (isValidElement<{ children?: ReactNode }>(node)) return textOf(node.props.children);
  return "";
}

function ResponseCode({ className, children }: ComponentProps<"code">) {
  const language = /language-([^\s]+)/.exec(className ?? "")?.[1] ?? "";
  const code = textOf(children).replace(/\n$/, "");
  const lines = useHighlightedCode(code, language);

  return (
    <CodeBlock size="sm">
      <CodeBlockHeader>
        <CodeBlockTitle>{language || "Code"}</CodeBlockTitle>
        <CodeBlockActions>
          <CodeBlockCopyButton value={code} />
        </CodeBlockActions>
      </CodeBlockHeader>
      <CodeBlockContent aria-label={language ? `${language} code` : "Code"}>
        {lines.map((line, index) => (
          <CodeBlockLine key={index}>{line}</CodeBlockLine>
        ))}
      </CodeBlockContent>
    </CodeBlock>
  );
}

/** Drops the `node` prop react-markdown passes before spreading onto the DOM. */
function dom<P extends { node?: unknown }>({ node: _node, ...props }: P) {
  return props;
}

const heading = "font-semibold text-foreground";

// Module scope keeps component identities stable across streaming renders.
const components: Components = {
  a: (props) => <ResponseLink {...dom(props)} />,
  code: (props) => <ResponseCode {...dom(props)} />,
  inlineCode: ({ className, ...props }) => (
    <code
      {...dom(props)}
      className={cn("rounded-sm bg-muted px-1 py-0.5 font-mono wrap-anywhere", className)}
    />
  ),
  h1: (props) => <h1 {...dom(props)} className={cn(heading, "text-xl")} />,
  h2: (props) => <h2 {...dom(props)} className={cn(heading, "text-lg")} />,
  h3: (props) => <h3 {...dom(props)} className={cn(heading, "text-base")} />,
  h4: (props) => <h4 {...dom(props)} className={heading} />,
  h5: (props) => <h5 {...dom(props)} className={heading} />,
  h6: (props) => <h6 {...dom(props)} className={heading} />,
  strong: (props) => <strong {...dom(props)} className="font-semibold" />,
  em: (props) => <em {...dom(props)} className="italic" />,
  del: (props) => <del {...dom(props)} className="line-through" />,
  ul: ({ className, ...props }) => (
    <ul
      {...dom(props)}
      className={cn(
        "flex list-disc flex-col gap-1 ps-6",
        className,
        className?.includes("contains-task-list") && "list-none ps-0",
      )}
    />
  ),
  ol: ({ className, ...props }) => (
    <ol
      {...dom(props)}
      className={cn(
        "flex list-decimal flex-col gap-1 ps-6",
        className,
        className?.includes("contains-task-list") && "list-none ps-0",
      )}
    />
  ),
  li: (props) => <li {...dom(props)} />,
  input: ({ checked, type }) =>
    type === "checkbox" ? (
      <input
        type="checkbox"
        checked={Boolean(checked)}
        disabled
        readOnly
        aria-label={checked ? "Completed task" : "Incomplete task"}
        className="me-2 align-middle accent-primary"
      />
    ) : null,
  blockquote: (props) => (
    <blockquote
      {...dom(props)}
      className="flex flex-col gap-2 border-s-2 ps-4 text-muted-foreground"
    />
  ),
  hr: (props) => <hr {...dom(props)} className="border-t" />,
  img: ({ alt, ...props }) => (
    <img {...dom(props)} alt={alt ?? ""} loading="lazy" className="max-w-full rounded-lg" />
  ),
  table: (props) => (
    <div role="region" aria-label="Table" tabIndex={0} className="w-full overflow-x-auto">
      <table {...dom(props)} className="w-full text-start text-sm" />
    </div>
  ),
  th: ({ className, ...props }) => (
    <th {...dom(props)} className={cn("border-b px-3 py-2 text-start font-medium", className)} />
  ),
  td: ({ className, ...props }) => (
    <td {...dom(props)} className={cn("border-b px-3 py-2 align-top", className)} />
  ),
};

type Plugin = NonNullable<StreamdownProps["rehypePlugins"]>[number];
type SanitizeSchema = { protocols?: Record<string, string[]> };

// Raw HTML stays off. Sanitising also has to let `aiux-cite:` links through.
const [sanitize, schema] = defaultRehypePlugins.sanitize as unknown as [
  Plugin,
  SanitizeSchema,
];
const rehypePlugins = [
  [
    sanitize,
    {
      ...schema,
      protocols: {
        ...schema.protocols,
        href: [...(schema.protocols?.href ?? []), "aiux-cite"],
      },
    },
  ],
] as unknown as Plugin[];

/** Streaming markdown for assistant text. */
export function Response({
  children,
  streaming = false,
  sources,
  renderCitation,
  onEvent,
  className,
}: ResponseProps) {
  const context = useMemo(
    () => ({ sources, renderCitation, onEvent }),
    [sources, renderCitation, onEvent],
  );

  return (
    <ResponseContext.Provider value={context}>
      <Streamdown
        className={cn("aie min-w-0 text-sm leading-relaxed wrap-break-word", className)}
        components={components}
        rehypePlugins={rehypePlugins}
        urlTransform={safeUrl}
        skipHtml
        controls={false}
        linkSafety={{ enabled: false }}
        mode={streaming ? "streaming" : "static"}
        isAnimating={streaming}
        {...(streaming ? { caret: "block" as const } : {})}
      >
        {children}
      </Streamdown>
    </ResponseContext.Provider>
  );
}
