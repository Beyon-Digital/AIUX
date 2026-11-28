import SwiftUI

// MARK: - Presentation

/// A folder or file in a tree built from flat paths.
public struct AIEFileTreeNode: Equatable, Identifiable, Sendable {
    public var name: String
    public var path: String
    public var kind: AIEFileTreeEntryKind
    /// Empty for files.
    public var children: [AIEFileTreeNode]

    public var id: String { path }

    public init(name: String, path: String, kind: AIEFileTreeEntryKind, children: [AIEFileTreeNode] = []) {
        self.name = name
        self.path = path
        self.kind = kind
        self.children = children
    }
}

/// The tree for a file tree, built once from its flat entries.
public struct AIEFileTreePresentation: Equatable, Sendable {
    public var nodes: [AIEFileTreeNode]

    public init(data: AIEFileTreeData) {
        nodes = Self.tree(from: data.entries)
    }

    /// Builds the tree from flat paths. Missing parent folders are created. Folders sort
    /// before files, then by name. A path that is another entry's parent is a folder.
    public static func tree(from entries: [AIEFileTreeEntryData]) -> [AIEFileTreeNode] {
        var kinds: [String: AIEFileTreeEntryKind] = [:]
        for entry in entries {
            let parts = entry.path.split(separator: "/").map(String.init)
            guard !parts.isEmpty else { continue }
            for depth in 1..<parts.count {
                kinds[parts[0..<depth].joined(separator: "/")] = .folder
            }
            let path = parts.joined(separator: "/")
            let isFolder = entry.kind == .folder || kinds[path] == .folder
            kinds[path] = isFolder ? .folder : .file
        }

        var childPaths: [String: [String]] = [:]
        for path in kinds.keys {
            childPaths[parentPath(of: path), default: []].append(path)
        }

        func nodes(under parent: String) -> [AIEFileTreeNode] {
            (childPaths[parent] ?? [])
                .map { path in
                    let kind = kinds[path] ?? .file
                    return AIEFileTreeNode(
                        name: lastComponent(of: path),
                        path: path,
                        kind: kind,
                        children: kind == .folder ? nodes(under: path) : []
                    )
                }
                .sorted { lhs, rhs in
                    if lhs.kind != rhs.kind { return lhs.kind == .folder }
                    return lhs.name.localizedCompare(rhs.name) == .orderedAscending
                }
        }
        return nodes(under: "")
    }

    /// A folder is open when the reader toggled it, else when `defaultExpanded` lists it.
    /// Without `defaultExpanded` every folder starts open.
    public static func isOpen(_ path: String, toggles: [String: Bool], defaultExpanded: [String]?) -> Bool {
        if let toggle = toggles[path] { return toggle }
        guard let defaultExpanded else { return true }
        return defaultExpanded.contains(path)
    }

    private static func parentPath(of path: String) -> String {
        guard let slash = path.lastIndex(of: "/") else { return "" }
        return String(path[..<slash])
    }

    private static func lastComponent(of path: String) -> String {
        guard let slash = path.lastIndex(of: "/") else { return path }
        return String(path[path.index(after: slash)...])
    }
}

// MARK: - Slots

/// One row. Folders show a rotating chevron and open or closed folder icon.
private struct AIEFileTreeRow: View {
    let node: AIEFileTreeNode
    let open: Bool
    let selected: Bool
    let onPress: () -> Void

    @AIEColors private var colors
    @AIECollapseMotion private var motion

    var body: some View {
        let isFolder = node.kind == .folder
        let icon: AIEIconName = isFolder ? (open ? .folderOpen : .folder) : .file
        let shape = RoundedRectangle(cornerRadius: AIERadius.md)

        Button(action: onPress) {
            HStack(spacing: AIESpace.s2) {
                if isFolder {
                    AIEIcon(.chevronRight)
                        .rotationEffect(.degrees(open ? 90 : 0))
                        .animation(motion.animation(opening: open), value: open)
                } else {
                    Color.clear.frame(width: AIESize.icon, height: AIESize.icon)
                }
                AIEIcon(icon)
                Text(node.name)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .buttonStyle(.aie(.ghost, size: .sm))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(selected ? colors.accent : .clear, in: shape)
        .accessibilityLabel(isFolder ? "\(node.name), \(open ? "expanded" : "collapsed")" : node.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The rows at one level. Open folders reveal their children, indented.
private struct AIEFileTreeBranch: View {
    let nodes: [AIEFileTreeNode]
    let selectedPath: String?
    let defaultExpanded: [String]?
    @Binding var toggles: [String: Bool]
    let onEvent: AIEEventHandler

    var body: some View {
        ForEach(nodes) { node in
            let isFolder = node.kind == .folder
            let open = isFolder && AIEFileTreePresentation.isOpen(
                node.path,
                toggles: toggles,
                defaultExpanded: defaultExpanded
            )

            AIEFileTreeRow(
                node: node,
                open: open,
                selected: !isFolder && selectedPath == node.path
            ) {
                if isFolder {
                    toggles[node.path] = !open
                } else {
                    onEvent(AIEEvent("aiux.file.select", ["path": .string(node.path)]))
                }
            }

            if !node.children.isEmpty {
                AIECollapsibleBody(isOpen: open, keepMounted: false) {
                    // Rows touch, as they do at the top level.
                    VStack(alignment: .leading, spacing: 0) {
                        AIEFileTreeBranch(
                            nodes: node.children,
                            selectedPath: selectedPath,
                            defaultExpanded: defaultExpanded,
                            toggles: $toggles,
                            onEvent: onEvent
                        )
                    }
                    .padding(.leading, AIESpace.s4)
                }
            }
        }
    }
}

/// Holds only the reader's folder toggles, so later folders get the default.
private struct AIEFileTreeState: View {
    let data: AIEFileTreeData
    let onEvent: AIEEventHandler

    @State private var toggles: [String: Bool] = [:]

    var body: some View {
        let presentation = AIEFileTreePresentation(data: data)

        VStack(alignment: .leading, spacing: 0) {
            AIEFileTreeBranch(
                nodes: presentation.nodes,
                selectedPath: data.selectedPath,
                defaultExpanded: data.defaultExpanded,
                toggles: $toggles,
                onEvent: onEvent
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("File tree")
    }
}

// MARK: - Data view

/// A flat list of paths as a tree. A folder press toggles it; a file press emits `aiux.file.select`.
///
///     AIEFileTreeView(data: AIEFileTreeData(entries: [AIEFileTreeEntryData(path: "src/index.ts")]))
public struct AIEFileTreeView: View {
    private let data: AIEFileTreeData
    private let onEvent: AIEEventHandler

    public init(data: AIEFileTreeData, onEvent: @escaping AIEEventHandler = { _ in }) {
        self.data = data
        self.onEvent = onEvent
    }

    public var body: some View {
        AIEFileTreeState(data: data, onEvent: onEvent)
    }
}
