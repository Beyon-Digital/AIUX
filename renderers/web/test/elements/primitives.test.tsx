import { render, screen, waitFor } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { isValidElement } from "react";
import { beforeAll, describe, expect, it, vi } from "vitest";
import {
  Attachment,
  AttachmentContent,
  AttachmentTitle,
  Badge,
  Bubble,
  BubbleContent,
  Button,
  CodeBlock,
  CodeBlockContent,
  CodeBlockCopyButton,
  Dialog,
  DialogContent,
  DialogTitle,
  DialogTrigger,
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuItem,
  DropdownMenuTrigger,
  highlightCode,
  HoverCard,
  HoverCardContent,
  HoverCardTrigger,
  InputGroup,
  InputGroupAddon,
  InputGroupButton,
  InputGroupTextarea,
  Item,
  ItemContent,
  ItemTitle,
  Marker,
  MarkerContent,
  Message,
  MessageContent,
  MessageScroller,
  MessageScrollerButton,
  MessageScrollerContent,
  MessageScrollerItem,
  MessageScrollerProvider,
  MessageScrollerViewport,
  Popover,
  PopoverContent,
  PopoverTrigger,
  Progress,
  Sheet,
  SheetContent,
  SheetTitle,
  SheetTrigger,
  Spinner,
  Tooltip,
  TooltipContent,
  TooltipProvider,
  TooltipTrigger,
  Trace,
  TraceCollapsible,
  TraceCollapsibleContent,
  TraceCollapsibleTrigger,
  TraceLine,
  TraceTitle,
} from "../../src/components/ui/index.js";
import {
  emit,
  formatDuration,
  hostName,
  Response,
} from "../../src/elements/index.js";

/** A design token as the highlighter names it: the host's, else AIUX's default. */
const token = (name: string) => `var(--${name}, var(--aie-default-${name}))`;

beforeAll(() => {
  // jsdom has no layout observers; Radix and the message scroller need them.
  class Observer {
    observe() {}
    unobserve() {}
    disconnect() {}
    takeRecords() {
      return [];
    }
  }
  vi.stubGlobal("ResizeObserver", Observer);
  vi.stubGlobal("IntersectionObserver", Observer);
});

describe("primitives", () => {
  it("renders the static primitives", () => {
    const { container } = render(
      <div className="aie">
        <Button variant="outline" size="icon-sm" aria-label="Add">
          +
        </Button>
        <Badge variant="secondary">Badge</Badge>
        <Spinner />
        <Progress value={40} aria-label="Context used" />
        <Item variant="outline">
          <ItemContent>
            <ItemTitle>Item title</ItemTitle>
          </ItemContent>
        </Item>
        <Marker variant="separator">
          <MarkerContent>Checkpoint</MarkerContent>
        </Marker>
        <Message align="end">
          <MessageContent>
            <Bubble variant="muted" align="end">
              <BubbleContent>Hello</BubbleContent>
            </Bubble>
          </MessageContent>
        </Message>
        <Attachment state="uploading">
          <AttachmentContent>
            <AttachmentTitle>report.pdf</AttachmentTitle>
          </AttachmentContent>
        </Attachment>
      </div>,
    );

    expect(screen.getByRole("button", { name: "Add" })).toHaveClass("size-8");
    expect(screen.getByRole("status", { name: "Loading" })).toBeInTheDocument();
    expect(screen.getByRole("progressbar", { name: "Context used" })).toHaveAttribute(
      "aria-valuenow",
      "40",
    );
    expect(container.querySelector('[data-slot="attachment"]')).toHaveAttribute(
      "data-state",
      "uploading",
    );
    expect(screen.getByText("Hello")).toBeInTheDocument();
  });

  it("toggles a trace collapsible and can keep its content mounted", async () => {
    const user = userEvent.setup();
    render(
      <Trace>
        <TraceCollapsible>
          <TraceCollapsibleTrigger>
            <TraceLine status="running">
              <TraceTitle>Researching</TraceTitle>
            </TraceLine>
          </TraceCollapsibleTrigger>
          <TraceCollapsibleContent>Unmounted detail</TraceCollapsibleContent>
        </TraceCollapsible>
        <TraceCollapsible>
          <TraceCollapsibleTrigger>More</TraceCollapsibleTrigger>
          <TraceCollapsibleContent keepMounted>Kept detail</TraceCollapsibleContent>
        </TraceCollapsible>
      </Trace>,
    );

    const trigger = screen.getByRole("button", { name: /Researching/ });
    expect(trigger).toHaveAttribute("aria-expanded", "false");
    expect(screen.queryByText("Unmounted detail")).not.toBeInTheDocument();
    expect(screen.getByText("Kept detail").parentElement).toHaveAttribute(
      "data-state",
      "closed",
    );

    await user.click(trigger);
    expect(trigger).toHaveAttribute("aria-expanded", "true");
    expect(screen.getByText("Unmounted detail")).toBeVisible();
  });

  it.each([
    [
      "popover",
      <Popover key="p">
        <PopoverTrigger>Open</PopoverTrigger>
        <PopoverContent>Body</PopoverContent>
      </Popover>,
    ],
    [
      "dialog",
      <Dialog key="d">
        <DialogTrigger>Open</DialogTrigger>
        <DialogContent aria-describedby={undefined}>
          <DialogTitle>Title</DialogTitle>
          Body
        </DialogContent>
      </Dialog>,
    ],
    [
      "sheet",
      <Sheet key="s">
        <SheetTrigger>Open</SheetTrigger>
        <SheetContent aria-describedby={undefined}>
          <SheetTitle>Title</SheetTitle>
          Body
        </SheetContent>
      </Sheet>,
    ],
    [
      "dropdown-menu",
      <DropdownMenu key="m">
        <DropdownMenuTrigger>Open</DropdownMenuTrigger>
        <DropdownMenuContent>
          <DropdownMenuItem>Body</DropdownMenuItem>
        </DropdownMenuContent>
      </DropdownMenu>,
    ],
  ])("opens the %s in a styled portal and closes on Escape", async (slot, node) => {
    expect(isValidElement(node)).toBe(true);
    const user = userEvent.setup();
    render(node);
    await user.click(screen.getByRole("button", { name: "Open" }));

    const content = document.querySelector(`[data-slot="${slot}-content"]`);
    expect(content).toHaveClass("aie");

    await user.keyboard("{Escape}");
    await waitFor(() =>
      expect(document.querySelector(`[data-slot="${slot}-content"]`)).toBeNull(),
    );
  });

  it("renders open tooltip and hover card portals with the root class", () => {
    render(
      <TooltipProvider>
        <Tooltip open>
          <TooltipTrigger>Tip</TooltipTrigger>
          <TooltipContent>Restore to this point</TooltipContent>
        </Tooltip>
        <HoverCard open>
          <HoverCardTrigger>Card</HoverCardTrigger>
          <HoverCardContent>Usage</HoverCardContent>
        </HoverCard>
      </TooltipProvider>,
    );
    expect(document.querySelector('[data-slot="tooltip-content"]')).toHaveClass("aie");
    expect(document.querySelector('[data-slot="hover-card-content"]')).toHaveClass("aie");
  });

  it("composes an input group", async () => {
    const user = userEvent.setup();
    render(
      <InputGroup>
        <InputGroupTextarea aria-label="Message" />
        <InputGroupAddon align="block-end">
          <InputGroupButton size="icon-sm" aria-label="Send">
            ^
          </InputGroupButton>
        </InputGroupAddon>
      </InputGroup>,
    );
    await user.type(screen.getByRole("textbox", { name: "Message" }), "hi");
    expect(screen.getByRole("textbox", { name: "Message" })).toHaveValue("hi");
    expect(screen.getByRole("button", { name: "Send" })).toHaveAttribute("type", "button");
  });

  it("renders the message scroller", () => {
    render(
      <MessageScrollerProvider autoScroll>
        <MessageScroller>
          <MessageScrollerViewport>
            <MessageScrollerContent>
              <MessageScrollerItem messageId="1" scrollAnchor>
                First message
              </MessageScrollerItem>
            </MessageScrollerContent>
          </MessageScrollerViewport>
          <MessageScrollerButton />
        </MessageScroller>
      </MessageScrollerProvider>,
    );
    expect(screen.getByText("First message")).toBeInTheDocument();
    expect(screen.getByText("Scroll to end")).toBeInTheDocument();
  });

  it("copies code and announces it", async () => {
    const user = userEvent.setup();
    const write = vi.spyOn(navigator.clipboard, "writeText");
    render(
      <CodeBlock>
        <CodeBlockCopyButton value="npm test" />
        <CodeBlockContent lineNumbers>npm test</CodeBlockContent>
      </CodeBlock>,
    );
    await user.click(screen.getByRole("button", { name: "Copy" }));
    expect(write).toHaveBeenCalledWith("npm test");
    expect(await screen.findByRole("button", { name: "Copied" })).toBeInTheDocument();
  });

  it("highlights code and ANSI output with token colours only", async () => {
    const colours = async (code: string, language: string) => {
      const { container, unmount } = render(<>{await highlightCode(code, language)}</>);
      const found = [...container.querySelectorAll("span")].map((s) => s.style.color);
      unmount();
      return found;
    };
    // Shiki stops tokenizing a line after 500 ms, which a cold grammar on a busy
    // machine can exceed. Compiled patterns are cached, so a retry completes.
    const ts = await vi.waitFor(async () => {
      const found = await colours('const name = "aiux" // note', "ts");
      expect(found).toContain(token("syntax-comment"));
      return found;
    }, 4000);
    expect(ts).toContain(token("syntax-keyword"));
    expect(ts).toContain(token("syntax-string"));

    const ansi = await colours("\u001b[31mfail\u001b[0m \u001b[32mok\u001b[0m", "ansi");
    expect(ansi).toContain(token("destructive"));
    expect(ansi).toContain(token("success"));
    for (const colour of [...ts, ...ansi]) expect(colour).not.toMatch(/#/);

    expect(await highlightCode("x", "not-a-language")).toBeNull();
  });
});

describe("shared helpers", () => {
  it("formats durations and host names", () => {
    expect(formatDuration(48_000)).toBe("48s");
    expect(formatDuration(65_000)).toBe("1m 5s");
    expect(formatDuration(59_600)).toBe("1m 0s");
    expect(hostName("https://docs.example.com/a?b=1")).toBe("docs.example.com");
    expect(hostName("not a url")).toBe("not a url");
  });

  it("emits an action with a payload", () => {
    const onEvent = vi.fn();
    emit(onEvent, "aiux.composer.cancel");
    expect(onEvent).toHaveBeenCalledWith({ action: "aiux.composer.cancel", payload: {} });
    expect(() => emit(undefined, "aiux.composer.cancel")).not.toThrow();
  });
});

describe("Response", () => {
  it("renders markdown blocks", async () => {
    render(
      <Response>
        {[
          "## Heading",
          "**bold** and `inline`",
          "- [x] done",
          "| a | b |\n| - | - |\n| 1 | 2 |",
          "```ts\nconst a = 1\n```",
        ].join("\n\n")}
      </Response>,
    );
    expect(screen.getByRole("heading", { level: 2, name: "Heading" })).toBeInTheDocument();
    expect(screen.getByText("bold").tagName).toBe("STRONG");
    expect(screen.getByText("inline").tagName).toBe("CODE");
    expect(screen.getByRole("checkbox", { name: "Completed task" })).toBeChecked();
    expect(screen.getByRole("table")).toBeInTheDocument();
    expect(await screen.findByRole("button", { name: "Copy" })).toBeInTheDocument();
    await waitFor(() =>
      expect(screen.getByText("const").style.color).toBe(token("syntax-keyword")),
    );
  });

  it("emits aiux.link.open", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<Response onEvent={onEvent}>[Docs](https://example.com/docs)</Response>);
    const link = screen.getByRole("link", { name: "Docs" });
    expect(link).toHaveAttribute("target", "_blank");
    await user.click(link);
    expect(onEvent).toHaveBeenCalledWith({
      action: "aiux.link.open",
      payload: { url: "https://example.com/docs" },
    });
  });

  it("renders aiux-cite links as citations", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(
      <Response
        onEvent={onEvent}
        sources={[{ id: "s1", url: "https://example.com/a", title: "Example" }]}
      >
        Claim [1](aiux-cite:s1) and [2](aiux-cite:missing).
      </Response>,
    );
    const citation = screen.getByRole("link", {
      name: "Source: Example, opens in a new tab",
    });
    await user.click(citation);
    expect(onEvent).toHaveBeenCalledWith({
      action: "aiux.citation.open",
      payload: { sourceId: "s1", url: "https://example.com/a" },
    });
    expect(screen.getAllByRole("link")).toHaveLength(1);
  });

  it("drops unsafe URLs and raw HTML", () => {
    const { container } = render(
      <Response>
        {'[bad](javascript:alert(1)) <img src="x" onerror="alert(1)"> <script>alert(1)</script>'}
      </Response>,
    );
    expect(screen.queryByRole("link")).not.toBeInTheDocument();
    expect(container.querySelector("script, img, [onerror]")).toBeNull();
  });

  it("hides unfinished markers while streaming", async () => {
    const { container } = render(<Response streaming>{"Some **unfinished"}</Response>);
    await waitFor(() => expect(container).toHaveTextContent("unfinished"));
    expect(container.textContent).not.toContain("**");
  });
});
