import type { FileTreeData } from "@beyond-digital/aiux-protocol-types/elements";
import { ChevronRightIcon, FileIcon, FolderIcon, FolderOpenIcon } from "lucide-react";
import { useState, type ComponentProps, type ReactNode } from "react";
import { Button } from "../components/ui/button.js";
import {
  Collapsible,
  CollapsibleContent,
} from "../components/ui/collapsible.js";
import { cn } from "../lib/utils.js";
import { emit, type ElementViewProps } from "./shared.js";

export type FileTreeNode = {
  name: string;
  path: string;
  kind: "file" | "folder";
  children: FileTreeNode[];
};

/**
 * Builds the tree from flat paths. Missing parent folders are created, and
 * folders sort before files, then by name.
 */
export function buildFileTree(entries: FileTreeData["entries"]): FileTreeNode[] {
  const root: FileTreeNode = { name: "", path: "", kind: "folder", children: [] };
  const nodes = new Map<string, FileTreeNode>([["", root]]);

  const ensure = (path: string, kind: FileTreeNode["kind"]): FileTreeNode => {
    const existing = nodes.get(path);
    if (existing) {
      // A path that is another entry's parent is a folder, whatever it was listed as.
      if (kind === "folder") existing.kind = "folder";
      return existing;
    }
    const cut = path.lastIndexOf("/");
    const parent = ensure(cut < 0 ? "" : path.slice(0, cut), "folder");
    const node: FileTreeNode = { name: path.slice(cut + 1), path, kind, children: [] };
    parent.children.push(node);
    nodes.set(path, node);
    return node;
  };

  for (const entry of entries) {
    const path = entry.path.split("/").filter(Boolean).join("/");
    if (path) ensure(path, entry.kind);
  }

  const sort = (list: FileTreeNode[]): FileTreeNode[] => {
    list.sort(
      (a, b) =>
        (a.kind === b.kind ? 0 : a.kind === "folder" ? -1 : 1) || a.name.localeCompare(b.name),
    );
    for (const node of list) sort(node.children);
    return list;
  };
  return sort(root.children);
}

export function FileTree({ className, ...props }: ComponentProps<"ul">) {
  return (
    <ul
      role="tree"
      data-slot="file-tree"
      className={cn("aie flex w-full min-w-0 flex-col", className)}
      {...props}
    />
  );
}

export type FileTreeRowProps = {
  name: string;
  kind: FileTreeNode["kind"];
  /** Zero for top-level rows. */
  depth: number;
  open?: boolean | undefined;
  selected?: boolean | undefined;
  onPress: () => void;
  /** Nested rows, rendered only for an open folder. */
  children?: ReactNode;
};

export function FileTreeRow({
  name,
  kind,
  depth,
  open = false,
  selected = false,
  onPress,
  children,
}: FileTreeRowProps) {
  const isFolder = kind === "folder";
  const Icon = isFolder ? (open ? FolderOpenIcon : FolderIcon) : FileIcon;

  return (
    <li role="none" data-slot="file-tree-item">
      <Button
        type="button"
        role="treeitem"
        variant="ghost"
        size="sm"
        aria-level={depth + 1}
        aria-expanded={isFolder ? open : undefined}
        aria-selected={isFolder ? undefined : selected}
        data-selected={!isFolder && selected ? true : undefined}
        className={cn(
          "w-full min-w-0 justify-start px-2 font-normal",
          !isFolder && selected && "bg-accent text-accent-foreground",
        )}
        onClick={onPress}
      >
        {isFolder ? (
          <ChevronRightIcon
            aria-hidden="true"
            className={cn(
              "transition-transform duration-(--aie-collapse-close) ease-(--aie-collapse-easing)",
              open && "rotate-90 duration-(--aie-collapse-open)",
            )}
          />
        ) : (
          <span aria-hidden="true" className="size-4 shrink-0" />
        )}
        <Icon aria-hidden="true" />
        <span className="min-w-0 truncate">{name}</span>
      </Button>
      {children ? (
        <Collapsible open={open}>
          <CollapsibleContent>{children}</CollapsibleContent>
        </Collapsible>
      ) : undefined}
    </li>
  );
}

/** A flat list of paths as a tree. Folders toggle; a file press emits its path. */
export function FileTreeView({ data, onEvent, className }: ElementViewProps<FileTreeData>) {
  // Only the reader's toggles are stored, so folders that appear later get the default.
  const [toggles, setToggles] = useState<Record<string, boolean>>({});
  const isOpen = (path: string): boolean =>
    toggles[path] ?? (data.defaultExpanded ? data.defaultExpanded.includes(path) : true);

  const renderNodes = (nodes: FileTreeNode[], depth: number): ReactNode[] =>
    nodes.map((node) => {
      const open = node.kind === "folder" && isOpen(node.path);
      return (
        <FileTreeRow
          key={node.path}
          name={node.name}
          kind={node.kind}
          depth={depth}
          open={open}
          selected={data.selectedPath === node.path}
          onPress={() => {
            if (node.kind === "folder") {
              setToggles((current) => ({ ...current, [node.path]: !open }));
            } else {
              emit(onEvent, "aiux.file.select", { path: node.path });
            }
          }}
        >
          {node.children.length > 0 ? (
            <ul role="group" className="flex flex-col ps-4">
              {renderNodes(node.children, depth + 1)}
            </ul>
          ) : undefined}
        </FileTreeRow>
      );
    });

  return <FileTree className={className}>{renderNodes(buildFileTree(data.entries), 0)}</FileTree>;
}
