import Foundation
import Testing

@testable import NibtreeKit

/// The colors that the current app gives, from the file that `src/lib/stores/tintCases.test.ts` checks too.
@Suite("Project color")
struct ProjectTintTests {
    private struct Cases: Decodable {
        struct Case: Decodable {
            let id: String
            let color: String
        }

        let colors: [Case]
    }

    @Test("is the current app's for the same project")
    func colors() throws {
        let tests = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let file = tests.appendingPathComponent("Fixtures/tint-cases.json")
        let cases = try CoreJSON.decode(Cases.self, from: Data(contentsOf: file)).colors
        #expect(Set(cases.map(\.color)) == Set(ProjectColor.allCases.map(\.rawValue)))
        for one in cases {
            #expect(ProjectColor.of(one.id).rawValue == one.color, "\(one.id)")
        }
    }

    @Test("shows none when it is off or nothing is open")
    func header() {
        #expect(ProjectColor.ofHeader(isOn: true, workspaceId: "/Users/me/kpd") == .of("/Users/me/kpd"))
        #expect(ProjectColor.ofHeader(isOn: false, workspaceId: "/Users/me/kpd") == nil)
        #expect(ProjectColor.ofHeader(isOn: true, workspaceId: nil) == nil)
    }
}
