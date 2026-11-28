import type { SourcesData } from "@beyond-digital/aiux-protocol-types/elements";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it, vi } from "vitest";
import {
  getSourcesTitle,
  Source,
  SourcesView,
  uniqueSources,
} from "../../src/elements/sources.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<SourcesData>("sources");

function fixture(name: string): SourcesData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No sources fixture "${name}"`);
  return found.data;
}

/** `title` is undefined when the view renders nothing. */
const expected: Record<
  string,
  { title?: string; open: boolean; rows: string[] }
> = {
  "several sources": {
    title: "Used 3 sources",
    open: false,
    rows: ["Caching guide", "Cache invalidation in practice", "wiki.example-corp.net"],
  },
  "single open": {
    title: "Used 1 source",
    open: true,
    rows: ["Webhook retry policy"],
  },
  "duplicate urls": {
    title: "Used 2 sources",
    open: false,
    rows: ["Caching guide", "Guide du cache 缓存指南"],
  },
  empty: { open: false, rows: [] },
};

describe("uniqueSources", () => {
  it("keeps the first source for each URL", () => {
    expect(uniqueSources(fixture("duplicate urls").sources).map((s) => s.id)).toEqual([
      "s1",
      "s3",
    ]);
  });
});

describe("getSourcesTitle", () => {
  it("pluralises the count", () => {
    expect(getSourcesTitle(0)).toBe("Used 0 sources");
    expect(getSourcesTitle(1)).toBe("Used 1 source");
    expect(getSourcesTitle(2)).toBe("Used 2 sources");
  });
});

describe("SourcesView", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("renders $name", ({ name, data }) => {
    const { title, open, rows } = expected[name]!;
    const { container } = render(<SourcesView data={data} className="custom" />);

    if (title === undefined) {
      expect(container).toBeEmptyDOMElement();
      return;
    }

    expect(container.firstElementChild).toHaveClass("aie", "custom");
    const trigger = screen.getByRole("button", { name: title });
    expect(trigger).toHaveAttribute("aria-expanded", String(open));

    if (open) {
      for (const row of rows) {
        expect(screen.getByRole("link", { name: `${row}, opens in a new tab` })).toBeVisible();
      }
    } else {
      expect(screen.queryByRole("link")).not.toBeInTheDocument();
    }
  });

  it("opens a row's URL in a new tab and emits the citation", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<SourcesView data={fixture("several sources")} onEvent={onEvent} />);

    await user.click(screen.getByRole("button", { name: "Used 3 sources" }));
    const link = screen.getByRole("link", { name: "wiki.example-corp.net, opens in a new tab" });
    expect(link).toHaveAttribute("href", "https://wiki.example-corp.net/platform/redis-ttl");
    expect(link).toHaveAttribute("target", "_blank");
    expect(link).toHaveAttribute("rel", "noreferrer noopener");

    await user.click(link);
    expect(onEvent.mock.calls).toEqual([
      [
        {
          action: "aiux.citation.open",
          payload: { sourceId: "s3", url: "https://wiki.example-corp.net/platform/redis-ttl" },
        },
      ],
    ]);
  });

  it("keeps the first title for a duplicated URL", async () => {
    const user = userEvent.setup();
    render(<SourcesView data={fixture("duplicate urls")} />);

    await user.click(screen.getByRole("button", { name: "Used 2 sources" }));
    expect(screen.getByRole("link", { name: "Caching guide, opens in a new tab" })).toBeVisible();
    expect(screen.queryByText("Caching guide (copy)")).not.toBeInTheDocument();
  });

  it("drops the href for a non-web URL", async () => {
    const user = userEvent.setup();
    render(
      <SourcesView
        data={{ sources: [{ id: "x", url: "javascript:alert(1)", title: "Unsafe" }] }}
      />,
    );

    await user.click(screen.getByRole("button", { name: "Used 1 source" }));
    // Without an href the row is not a link, so find it by its label.
    expect(screen.getByLabelText("Unsafe, opens in a new tab")).not.toHaveAttribute("href");
  });

  it("keeps the reader's toggle through rerenders", async () => {
    const user = userEvent.setup();
    const data = { ...fixture("several sources"), defaultOpen: true };
    const { rerender } = render(<SourcesView data={data} />);
    const trigger = () => screen.getByRole("button", { name: "Used 3 sources" });
    expect(trigger()).toHaveAttribute("aria-expanded", "true");

    await user.click(trigger());
    rerender(<SourcesView data={{ ...data, defaultOpen: false }} />);
    expect(trigger()).toHaveAttribute("aria-expanded", "false");
    rerender(<SourcesView data={{ ...data, defaultOpen: true }} />);
    expect(trigger()).toHaveAttribute("aria-expanded", "false");
  });
});

describe("Source", () => {
  it("shows the host when the source has no title", () => {
    render(<Source source={{ id: "s9", url: "https://example.org/a/b" }} />);
    expect(screen.getByRole("link", { name: "example.org, opens in a new tab" })).toBeVisible();
  });
});
