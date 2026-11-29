import type { InlineCitationData } from "@beyond-digital/aiux-protocol-types/elements";
import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it, vi } from "vitest";
import {
  getInlineCitationPresentation,
  InlineCitationView,
} from "../../src/elements/inline-citation.js";
import { MessageResponse } from "../../src/elements/message.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<InlineCitationData>("inline-citation");

function fixture(name: string): InlineCitationData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No inline-citation fixture "${name}"`);
  return found.data;
}

const expected: Record<string, string | undefined> = {
  "single source": "docs.example-runtime.dev",
  "several sources": "aws.example-cloud.dev +2",
  "no sentence": "github.example-org.dev",
  "no sources": undefined,
};

describe("getInlineCitationPresentation", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it.each(cases)("labels $name", ({ name, data }) => {
    const label = expected[name];
    expect(getInlineCitationPresentation(data)).toEqual(label ? { label } : {});
  });
});

describe("a source without a URL", () => {
  const source = { id: "s", url: "", title: "Pagination notes" };

  it("is named by its title", () => {
    expect(getInlineCitationPresentation({ sources: [source, source] })).toEqual({
      label: "Pagination notes +1",
    });
    expect(getInlineCitationPresentation({ sources: [{ id: "x", url: "" }] })).toEqual({
      label: "Source",
    });
  });

  it("labels a markdown citation that has no link text", () => {
    render(<MessageResponse sources={[source]}>{"See [](aiux-cite:s)."}</MessageResponse>);
    expect(screen.getByRole("button", { name: /Pagination notes/ })).toBeInTheDocument();
  });
});

describe("InlineCitationView", () => {
  it.each(cases)("renders $name", ({ name, data }) => {
    const { container } = render(<InlineCitationView data={data} className="custom" />);
    const label = expected[name];

    expect(container.firstElementChild).toHaveClass("aie", "custom");
    if (data.text) expect(screen.getByText(data.text)).toBeInTheDocument();
    if (label) {
      expect(screen.getByRole("button", { name: label })).toHaveAttribute(
        "aria-expanded",
        "false",
      );
    } else {
      expect(screen.queryByRole("button")).not.toBeInTheDocument();
    }
  });

  it("renders nothing without text or sources", () => {
    const { container } = render(<InlineCitationView data={{ sources: [] }} />);
    expect(container).toBeEmptyDOMElement();
  });

  it("lists every source and emits when one is opened", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<InlineCitationView data={fixture("several sources")} onEvent={onEvent} />);

    await user.click(screen.getByRole("button", { name: "aws.example-cloud.dev +2" }));
    expect(screen.getByRole("dialog", { name: "Sources" })).toBeVisible();
    expect(screen.getByText(/Without jitter/).tagName).toBe("BLOCKQUOTE");
    expect(onEvent).not.toHaveBeenCalled();

    // A source without a title is named by its host.
    const link = screen.getByRole("link", {
      name: "blog.example-eng.io, opens in a new tab",
    });
    expect(link).toHaveAttribute("target", "_blank");
    await user.click(link);

    expect(onEvent.mock.calls).toEqual([
      [
        {
          action: "aiux.citation.open",
          payload: { sourceId: "s2", url: "https://blog.example-eng.io/retries-at-scale" },
        },
      ],
    ]);
  });

  it("keeps unsafe URLs inert", async () => {
    const user = userEvent.setup();
    render(
      <InlineCitationView
        data={{ sources: [{ id: "x", url: "javascript:alert(1)", title: "Bad" }] }}
      />,
    );
    await user.click(screen.getByRole("button"));
    expect(screen.getByLabelText("Bad, opens in a new tab")).not.toHaveAttribute("href");
  });
});
