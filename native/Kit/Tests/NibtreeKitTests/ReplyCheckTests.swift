import Foundation
import Testing

@testable import NibtreeKit

@Suite("Reply check")
struct ReplyCheckTests {
    private struct Item: Codable {
        let name: String
        let size: Int?
    }

    private struct Reply: Codable {
        let items: [Item]
    }

    private func problems(_ replies: [String], leftOut: [String: String] = [:]) throws -> [String] {
        var check = ReplyCheck("test", leftOut: leftOut)
        for reply in replies {
            try check.add(Data(reply.utf8), as: Reply.self)
        }
        return check.problems
    }

    @Test("passes a reply Swift knows completely, with a null that another item fills")
    func passes() throws {
        let found = try problems([#"{"items":[{"name":"a","size":null},{"name":"b","size":2}]}"#])
        #expect(found == [])
    }

    @Test("names the path of a field Swift lacks")
    func findsNewField() throws {
        let found = try problems([#"{"items":[{"name":"a","size":1,"color":"red"}],"total":1}"#])
        #expect(found == ["items[].color: Swift lacks it", "total: Swift lacks it"])
    }

    @Test("does not let a field pass that is always null, unless it is left out with a reason")
    func findsNulls() throws {
        let reply = #"{"items":[{"name":"a","size":null}]}"#
        let found = try problems([reply])
        #expect(found == ["items[].size: null in every reply, or Swift lacks it"])
        let allowed = try problems([reply], leftOut: ["items[].size": "no item here has one"])
        #expect(allowed == [])
    }
}
