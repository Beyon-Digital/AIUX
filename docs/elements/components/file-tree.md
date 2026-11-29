# File tree

Shows a flat list of file paths as a tree of folders and files, and reports which file the reader picked.

## When to use

Use `file-tree` when the agent or the host has a set of paths to show, such as the files a change touches or the files in a workspace, and the reader may want to open one.

| Need | Use |
| --- | --- |
| Paths as a browsable tree, with a file press | `file-tree` |
| The location of an error in code | `stack-trace` |

The element takes paths, not nested objects. Give every file and every folder that holds files as an entry, or let the element create missing folders for you.

## Quick start

A file press emits `aiux.file.select`. A folder press only opens or closes the folder, so the host does not see it.

### Web

```tsx check
import type { FileTreeData } from "@beyond-digital/aiux-protocol-types/elements";
import { FileTreeView } from "@beyond-digital/aiux-web/elements";

declare function openFile(path: string): void;

const workspace: FileTreeData = {
  entries: [
    { path: "src", kind: "folder" },
    { path: "src/index.ts", kind: "file" },
    { path: "src/components", kind: "folder" },
    { path: "src/components/Button.tsx", kind: "file" },
    { path: "docs", kind: "folder" },
    { path: "docs/ux-notes.md", kind: "file" },
    { path: "README.md", kind: "file" },
  ],
  selectedPath: "src/index.ts",
};

export function WorkspaceFiles({ selectedPath }: { selectedPath?: string }) {
  return (
    <FileTreeView
      data={{ ...workspace, selectedPath }}
      onEvent={(event) => {
        if (event.action === "aiux.file.select") openFile(String(event.payload.path ?? ""));
      }}
    />
  );
}
```

### SwiftUI

```swift check
import SwiftUI
import AIUXElements

struct WorkspaceFiles: View {
    let selectedPath: String?
    let onOpen: (String) -> Void

    private let entries: [AIEFileTreeEntryData] = [
        AIEFileTreeEntryData(path: "src", kind: .folder),
        AIEFileTreeEntryData(path: "src/index.ts"),
        AIEFileTreeEntryData(path: "src/components", kind: .folder),
        AIEFileTreeEntryData(path: "src/components/Button.tsx"),
        AIEFileTreeEntryData(path: "README.md"),
    ]

    var body: some View {
        AIEFileTreeView(
            data: AIEFileTreeData(entries: entries, selectedPath: selectedPath)
        ) { event in
            guard event.action == "aiux.file.select",
                  case .string(let path)? = event.payload["path"]
            else { return }
            onOpen(path)
        }
    }
}
```

### Compose

```kotlin check
import aiux.elements.elements.AIEFileTreeView
import aiux.elements.model.AIEFileEntryKind
import aiux.elements.model.AIEFileTreeData
import aiux.elements.model.AIEFileTreeEntryData
import androidx.compose.runtime.Composable
import kotlinx.serialization.json.jsonPrimitive

@Composable
fun WorkspaceFiles(selectedPath: String?, onOpen: (String) -> Unit) {
    AIEFileTreeView(
        data = AIEFileTreeData(
            entries = listOf(
                AIEFileTreeEntryData(path = "src", kind = AIEFileEntryKind.FOLDER),
                AIEFileTreeEntryData(path = "src/index.ts"),
                AIEFileTreeEntryData(path = "src/components", kind = AIEFileEntryKind.FOLDER),
                AIEFileTreeEntryData(path = "src/components/Button.tsx"),
                AIEFileTreeEntryData(path = "README.md"),
            ),
            selectedPath = selectedPath,
        ),
        onEvent = { event ->
            if (event.action == "aiux.file.select") {
                event.payload["path"]?.jsonPrimitive?.content?.let(onOpen)
            }
        },
    )
}
```

### Expo

```tsx check
import { AIFileTree } from "@beyond-digital/aiux-expo/elements";
import type { FileTreeData } from "@beyond-digital/aiux-expo/elements";

declare function openFile(path: string): void;

const changed: FileTreeData = {
  entries: [
    { path: "src", kind: "folder" },
    { path: "src/lib/format-date.ts", kind: "file" },
    { path: "src/app.ts", kind: "file" },
  ],
  defaultExpanded: ["src"],
};

export function ChangedFiles() {
  return (
    <AIFileTree
      data={changed}
      onEvent={(event) => {
        if (event.action === "aiux.file.select") openFile(String(event.payload.path ?? ""));
      }}
    />
  );
}
```

## Composing with slot components

Web exposes the tree builder and the row. Compose exposes the row. SwiftUI exposes the tree builder as `AIEFileTreePresentation`, and the data view is the only view.

Web builds the tree with `buildFileTree` and draws each level with `FileTree` and `FileTreeRow`. Every folder here starts open:

```tsx check
import type { FileTreeNode } from "@beyond-digital/aiux-web/elements";
import { FileTree, FileTreeRow, buildFileTree } from "@beyond-digital/aiux-web/elements";
import type { FileTreeData } from "@beyond-digital/aiux-protocol-types/elements";

function Nodes({
  nodes,
  depth,
  selectedPath,
  onOpen,
}: {
  nodes: FileTreeNode[];
  depth: number;
  selectedPath?: string | undefined;
  onOpen: (path: string) => void;
}) {
  return (
    <>
      {nodes.map((node) => (
        <FileTreeRow
          key={node.path}
          name={node.name}
          kind={node.kind}
          depth={depth}
          open={node.kind === "folder"}
          selected={node.path === selectedPath}
          onPress={() => {
            if (node.kind === "file") onOpen(node.path);
          }}
        >
          {node.children.length > 0 ? (
            <FileTree>
              <Nodes
                nodes={node.children}
                depth={depth + 1}
                selectedPath={selectedPath}
                onOpen={onOpen}
              />
            </FileTree>
          ) : undefined}
        </FileTreeRow>
      ))}
    </>
  );
}

export function ProjectTree({
  data,
  onOpen,
}: {
  data: FileTreeData;
  onOpen: (path: string) => void;
}) {
  return (
    <FileTree>
      <Nodes
        nodes={buildFileTree(data.entries)}
        depth={0}
        selectedPath={data.selectedPath}
        onOpen={onOpen}
      />
    </FileTree>
  );
}
```

Compose draws single rows with `AIEFileTreeRow`. The host controls the open state and the depth:

```kotlin check
import aiux.elements.elements.AIEFileTreeRow
import aiux.elements.model.AIEFileEntryKind
import androidx.compose.foundation.layout.Column
import androidx.compose.runtime.Composable

@Composable
fun SelectedRows(onOpen: (String) -> Unit) {
    Column {
        AIEFileTreeRow(
            name = "src",
            kind = AIEFileEntryKind.FOLDER,
            depth = 0,
            open = true,
            selected = false,
            onPress = {},
        )
        AIEFileTreeRow(
            name = "index.ts",
            kind = AIEFileEntryKind.FILE,
            depth = 1,
            open = false,
            selected = true,
            onPress = { onOpen("src/index.ts") },
        )
    }
}
```

## Open and closed defaults

- Without `defaultExpanded`, every folder starts open.
- With `defaultExpanded`, only the folders listed there start open. Folders that are not in the list start closed. Folders added later follow the same rule.
- A folder press toggles it. The element keeps the reader's toggles while the tree is on screen. Once a folder has been toggled, that choice wins over `defaultExpanded`.
- Opening and closing a folder uses the collapsible motion: 200 ms to open and 160 ms to close, ease-out. The chevron turns 90 degrees at the same time. Reduced motion makes it instant.

## States

| State | Data | What the reader sees |
| --- | --- | --- |
| Folder, open | folder with children, no toggle or listed in `defaultExpanded` | A down-turned chevron and an open-folder icon. Children are indented 16 px or dp. |
| Folder, closed | folder not in `defaultExpanded`, or toggled closed | A right-turned chevron and a folder icon. Children are hidden. |
| File | `kind: "file"` | A file icon. Pressing it emits `aiux.file.select`. |
| Selected file | `selectedPath` matches the path | The accent background and the selected state. |
| Missing parent | a file whose folders are not entries | The missing folders are created and shown as folders. |
| Empty | `entries: []` | No rows. |

## Events

| Action | Payload | What the host should do |
| --- | --- | --- |
| `aiux.file.select` | `path`, `messageId?`, `partId?` | Open or show the file. Then send the same tree again with `selectedPath` set to `path`. |

The element does not store the selected file. Only folder toggles are kept, so the host must send `selectedPath` each time the selection changes.

## Behaviour and accessibility

- Entries are flat paths. Sibling order is folders first, then by name.
- Paths can use any Unicode characters, including accented and non-Latin names.
- On web, rows use tree semantics: each row has its level, folders report whether they are expanded, and files report whether they are selected.
- The state of a row comes from its icon, chevron and selected background together, so colour is not the only signal.
- Each row is at least 44 pt on Apple platforms and 48 dp on Android.

Reference: [File tree API](../reference/file-tree.md).
