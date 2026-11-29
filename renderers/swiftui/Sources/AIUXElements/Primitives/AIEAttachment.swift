import SwiftUI

public enum AIEAttachmentSize: CaseIterable, Sendable {
    case regular, sm, xs

    var mediaSize: CGFloat {
        switch self {
        case .regular: AIESize.control
        case .sm: AIESize.controlSm
        case .xs: AIESize.controlXs
        }
    }

    var padding: CGFloat { self == .regular ? AIESpace.s3 : AIESpace.s2 }

    var titleStyle: AIETextStyle { self == .regular ? .sm : .xs }
}

/// File or image chip. States: idle, uploading, processing, error, done.
/// Uploading and processing shimmer the name; errors show the reason as text.
///
///     AIEAttachment(data: file, size: .sm, onTap: open) { remove(file) }
///
/// Without `onRemove`, no remove button is shown.
public struct AIEAttachment: View {
    private let data: AIEAttachmentData
    private let size: AIEAttachmentSize
    private let vertical: Bool
    private let onTap: (() -> Void)?
    private let onRemove: (() -> Void)?

    @AIEColors private var colors

    public init(
        data: AIEAttachmentData,
        size: AIEAttachmentSize = .regular,
        vertical: Bool = false,
        onTap: (() -> Void)? = nil,
        onRemove: (() -> Void)? = nil
    ) {
        self.data = data
        self.size = size
        self.vertical = vertical
        self.onTap = onTap
        self.onRemove = onRemove
    }

    /// Status line under the name, or nil when there is nothing to say.
    static func status(for data: AIEAttachmentData) -> String? {
        switch data.state ?? .idle {
        case .idle, .done:
            return data.sizeBytes.map { ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .file) }
        case .uploading:
            guard let progress = data.progress else { return "Uploading" }
            return "Uploading \(Int((AIEProgress.normalized(progress) * 100).rounded()))%"
        case .processing:
            return "Processing"
        case .error:
            return data.errorText ?? "Upload failed"
        }
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: AIERadius.lg)
        let layout = vertical
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: AIESpace.s2))
            : AnyLayout(HStackLayout(alignment: .center, spacing: AIESpace.s2))
        HStack(alignment: .center, spacing: AIESpace.s2) {
            if let onTap {
                Button(action: onTap) { chip(layout) }
                    .buttonStyle(.plain)
            } else {
                chip(layout)
            }
            if let onRemove {
                Button(action: onRemove) {
                    AIEIcon(.x)
                }
                .buttonStyle(.aie(.ghost, size: .iconXs))
                .accessibilityLabel("Remove \(data.name)")
            }
        }
        .padding(size.padding)
        .frame(maxWidth: AIESpace.s16 * 4, alignment: .leading)
        .background(colors.background, in: shape)
        .overlay {
            shape.strokeBorder(isError ? colors.destructive : colors.border, lineWidth: 1)
        }
    }

    private var isError: Bool { data.state == .error }

    private func chip(_ layout: AnyLayout) -> some View {
        layout {
            media
            VStack(alignment: .leading, spacing: AIESpace.s1) {
                Text(data.name)
                    .aieText(size.titleStyle, weight: .medium)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(isError ? colors.destructive : colors.foreground)
                    .aieShimmer(active: isBusy)
                if let status = Self.status(for: data) {
                    Text(status)
                        .aieText(.xs)
                        .lineLimit(2)
                        .foregroundStyle(isError ? colors.destructive : colors.mutedForeground)
                }
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var isBusy: Bool {
        let state = data.state ?? .idle
        return state == .uploading || state == .processing
    }

    @ViewBuilder
    private var media: some View {
        let shape = RoundedRectangle(cornerRadius: AIERadius.md)
        if let url = imageURL {
            AsyncImage(url: url) { image in
                image
                    .resizable()
                    .scaledToFill()
            } placeholder: {
                shape.fill(colors.muted)
            }
            .frame(width: size.mediaSize, height: size.mediaSize)
            .clipShape(shape)
            .accessibilityHidden(true)
        } else {
            AIEIcon(iconName)
                .foregroundStyle(colors.mutedForeground)
                .frame(width: size.mediaSize, height: size.mediaSize)
                .background(colors.muted, in: shape)
        }
    }

    private var imageURL: URL? {
        guard data.mediaType?.hasPrefix("image/") == true, let raw = data.url else { return nil }
        return URL(string: raw)
    }

    private var iconName: AIEIconName {
        let type = data.mediaType ?? ""
        if type.hasPrefix("image/") { return .image }
        if type.hasPrefix("text/") || type == "application/pdf" { return .fileText }
        return .file
    }
}

/// Horizontal row of attachments that scrolls sideways, with an edge fade.
///
///     AIEAttachmentGroup {
///         ForEach(files) { AIEAttachment(data: $0) }
///     }
public struct AIEAttachmentGroup<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: AIESpace.s2) {
                content
            }
        }
        .aieScrollFade(.horizontal)
    }
}
