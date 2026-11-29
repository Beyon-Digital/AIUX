import type { FileTreeData } from "@beyond-digital/aiux-protocol-types/elements";
import { render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it, vi } from "vitest";
import { buildFileTree, FileTreeView } from "../../src/elements/file-tree.js";
import { loadFixture } from "./fixtures.js";

const cases = loadFixture<FileTreeData>("file-tree");

function fixture(name: string): FileTreeData {
  const found = cases.find((c) => c.name === name);
  if (!found) throw new Error(`No file-tree fixture "${name}"`);
  return found.data;
}

// Visible rows: every entry, minus the children of closed folders.
const expected: Record<string, number> = {
  default: 11,
  "collapsed by default": 5,
  "missing parent folders": 10,
  empty: 0,
};

const row = (name: string) => screen.getByRole("treeitem", { name });

describe("buildFileTree", () => {
  it("has an expectation for every fixture case", () => {
    expect(cases.map((c) => c.name).sort()).toEqual(Object.keys(expected).sort());
  });

  it("sorts folders first, then by name", () => {
    const names = buildFileTree(fixture("default").entries).map((node) => node.name);
    expect(names).toEqual(["docs", "src", "package.json", "README.md"]);
  });

  it("creates missing parent folders", () => {
    const tree = buildFileTree(fixture("missing parent folders").entries);
    const api = tree.find((node) => node.name === "src")!.children.find((n) => n.name === "api")!;
    expect(api).toMatchObject({ kind: "folder", path: "src/api" });
    expect(api.children.map((n) => [n.name, n.kind])).toEqual([
      ["errors", "folder"],
      ["client.ts", "file"],
    ]);
  });

  it("treats a path that has children as a folder", () => {
    const tree = buildFileTree([
      { path: "lib", kind: "file" },
      { path: "lib/a.ts", kind: "file" },
    ]);
    expect(tree).toMatchObject([{ name: "lib", kind: "folder", children: [{ name: "a.ts" }] }]);
  });
});

describe("FileTreeView", () => {
  it.each(cases)("renders $name", ({ name, data }) => {
    const { container } = render(<FileTreeView data={data} className="custom" />);
    expect(container.firstElementChild).toHaveClass("aie", "custom");
    expect(screen.queryAllByRole("treeitem")).toHaveLength(expected[name]!);
  });

  it("opens every folder by default and marks the selected file", () => {
    render(<FileTreeView data={fixture("default")} />);

    expect(row("src")).toHaveAttribute("aria-expanded", "true");
    expect(row("components")).toHaveAttribute("aria-expanded", "true");
    expect(row("index.ts")).toHaveAttribute("aria-selected", "true");
    expect(row("Button.tsx")).toHaveAttribute("aria-selected", "false");
    expect(row("Button.tsx")).toHaveAttribute("aria-level", "3");
  });

  it("only opens the listed folders when defaultExpanded is set", () => {
    render(<FileTreeView data={fixture("collapsed by default")} />);

    expect(row("src")).toHaveAttribute("aria-expanded", "true");
    expect(row("components")).toHaveAttribute("aria-expanded", "true");
    expect(row("lib")).toHaveAttribute("aria-expanded", "false");
    expect(screen.queryByRole("treeitem", { name: "cache.ts" })).not.toBeInTheDocument();
  });

  it("emits the path of a pressed file", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<FileTreeView data={fixture("default")} onEvent={onEvent} />);

    await user.click(row("Button.tsx"));
    expect(onEvent.mock.calls).toEqual([
      [{ action: "aiux.file.select", payload: { path: "src/components/Button.tsx" } }],
    ]);
  });

  it("toggles a folder without selecting anything", async () => {
    const user = userEvent.setup();
    const onEvent = vi.fn();
    render(<FileTreeView data={fixture("default")} onEvent={onEvent} />);

    await user.click(row("src"));
    expect(row("src")).toHaveAttribute("aria-expanded", "false");
    expect(screen.queryByRole("treeitem", { name: "index.ts" })).not.toBeInTheDocument();
    expect(onEvent).not.toHaveBeenCalled();
  });

  it("keeps the reader's folder choice when entries change", async () => {
    const user = userEvent.setup();
    const data = fixture("default");
    const { rerender } = render(<FileTreeView data={data} />);

    await user.click(row("docs"));
    rerender(<FileTreeView data={{ ...data, entries: [...data.entries, { path: "docs/new.md", kind: "file" }] }} />);
    expect(row("docs")).toHaveAttribute("aria-expanded", "false");
    expect(screen.queryByRole("treeitem", { name: "new.md" })).not.toBeInTheDocument();
  });

  it("indents children inside their folder's group", () => {
    render(<FileTreeView data={fixture("default")} />);
    const group = row("index.ts").closest("ul");
    expect(group).toHaveAttribute("role", "group");
    expect(group).toHaveClass("ps-4");
    expect(within(group!).getByRole("treeitem", { name: "Button.tsx" })).toBeInTheDocument();
  });
});
