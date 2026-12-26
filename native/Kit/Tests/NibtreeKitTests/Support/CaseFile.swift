import Foundation

@testable import NibtreeKit

/// What both apps read from a settings file (`Fixtures/`). A Vitest test checks the same files against the current app.
struct CaseFile: Decodable {
    struct Case: Decodable {
        let what: String
        let file: JSONValue
        /// What differs from the defaults.
        let reads: ConfigFile
        /// The keys a save gives back.
        let unknown: ConfigFile?
    }

    /// The keys that a later part of the plan checks.
    let later: [String]
    let defaults: ConfigFile
    let cases: [Case]
    let words: [String: [String]]?
    let themes: [String: [String]]?

    static let settings = Result { try read("settings-cases.json") }
    static let state = Result { try read("state-cases.json") }

    private static func read(_ name: String) throws -> CaseFile {
        let tests = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let file = tests.appendingPathComponent("Fixtures/\(name)")
        return try CoreJSON.decode(CaseFile.self, from: Data(contentsOf: file))
    }

    func withoutLater(_ file: ConfigFile) -> ConfigFile {
        file.filter { !later.contains($0.key) }
    }

    /// The keys whose value is not the default.
    func changed(_ file: ConfigFile) -> ConfigFile {
        withoutLater(file).filter { defaults[$0.key] != $0.value }
    }
}
