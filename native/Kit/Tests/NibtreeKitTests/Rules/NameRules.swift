import Foundation

@testable import NibtreeKit

/// `src/lib/views/files/nameRules.cases.json`, which the current app and the core read too.
struct NameRules: Decodable {
    struct Name: Decodable {
        let name: String
        let prefix: String?
        let `repeat`: Int?
        let nested: Bool
        let code: String

        var text: String { (prefix ?? "") + String(repeating: name, count: `repeat` ?? 1) }
    }

    struct Taken: Decodable {
        let name: String
        let taken: [String]
        let nested: Bool?
        let current: String?
        let ignoreCase: Bool
        let code: String
        let takenName: String?
    }

    struct Source: Decodable {
        let path: String
    }

    struct Move: Decodable {
        let about: String
        let sources: [Source]
        let target: String
        let result: String
    }

    let names: [Name]
    let taken: [Taken]
    let moves: [Move]

    static func read() throws -> NameRules {
        let repository = (0..<6).reduce(URL(fileURLWithPath: #filePath)) { url, _ in url.deletingLastPathComponent() }
        let file = repository.appendingPathComponent("src/lib/views/files/nameRules.cases.json")
        return try JSONDecoder().decode(NameRules.self, from: Data(contentsOf: file))
    }
}
