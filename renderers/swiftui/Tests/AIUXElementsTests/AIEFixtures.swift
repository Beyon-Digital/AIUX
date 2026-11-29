import Foundation

/// One entry of `design/fixtures/elements/<id>.json`.
struct AIEFixtureCase<Value: Decodable>: Decodable {
    let name: String
    let data: Value
}

private struct AIEFixtureFile<Value: Decodable>: Decodable {
    let cases: [AIEFixtureCase<Value>]
}

private struct AIEMissingFixture: Error {
    let name: String
}

/// Loads the fixtures shared by every renderer.
///
///     let cases = try AIEFixtures.cases("tool", of: AIEToolData.self)
///     let data = try AIEFixtures.data("tool", "output error", of: AIEToolData.self)
enum AIEFixtures {
    /// `design/fixtures/elements`, found relative to this file (Tests/AIUXElementsTests).
    private static var directory: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // AIUXElementsTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // swiftui
            .deletingLastPathComponent() // renderers
            .deletingLastPathComponent() // repo root
            .appendingPathComponent("design/fixtures/elements", isDirectory: true)
    }

    static func cases<Value: Decodable>(
        _ element: String,
        of type: Value.Type
    ) throws -> [AIEFixtureCase<Value>] {
        let url = directory.appendingPathComponent("\(element).json")
        return try JSONDecoder().decode(AIEFixtureFile<Value>.self, from: Data(contentsOf: url)).cases
    }

    /// The data of one named case.
    static func data<Value: Decodable>(_ element: String, _ name: String, of type: Value.Type) throws -> Value {
        guard let found = try cases(element, of: type).first(where: { $0.name == name }) else {
            throw AIEMissingFixture(name: "\(element): \(name)")
        }
        return found.data
    }
}
