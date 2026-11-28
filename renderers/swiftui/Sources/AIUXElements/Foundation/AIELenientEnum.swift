import Foundation

/// String enums that decode unknown wire values to their first case.
public protocol AIELenientEnum: RawRepresentable, CaseIterable, Codable, Hashable, Sendable
where RawValue == String {}

public extension AIELenientEnum {
    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: raw) ?? Self.allCases.first!
    }
}
