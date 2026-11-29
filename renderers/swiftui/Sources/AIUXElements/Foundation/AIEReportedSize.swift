import CoreGraphics

/// What a host view last reported for an element's content, so an unchanged
/// size is not sent twice.
public struct AIEReportedSize {
    private var last: CGSize?

    public init() {}

    /// The size to report, its height rounded up to a whole point, or `nil` when
    /// there is nothing new. A zero width means the host has not been laid out,
    /// so its height is not real either.
    public mutating func report(_ size: CGSize) -> CGSize? {
        guard size.width > 0 else { return nil }
        let next = CGSize(width: size.width, height: size.height.rounded(.up))
        guard next != last else { return nil }
        last = next
        return next
    }
}
