import Foundation
import Testing

@testable import NibtreeKit

@Suite("Core JSON")
struct CoreJSONTests {
    private func text(_ data: Data) -> String {
        String(decoding: data, as: UTF8.self)
    }

    /// The arguments line of a raw body and the text after it.
    private func split(_ body: Data) throws -> (JSONValue, String) {
        let newline = try #require(body.firstIndex(of: UInt8(ascii: "\n")))
        let arguments = try CoreJSON.decode(JSONValue.self, from: Data(body[..<newline]))
        return (arguments, text(Data(body[body.index(after: newline)...])))
    }

    // The cases of src/lib/rawBody.test.ts.

    @Test("puts the arguments on the first line and the text after it")
    func rawBody() throws {
        let body = try RawBody.data(["repoPath": "/repo\nwith newline", "filePath": "a.txt"], text: "line 1\nline 2\n")
        let (arguments, rest) = try split(body)
        #expect(arguments == .object(["repoPath": .string("/repo\nwith newline"), "filePath": .string("a.txt")]))
        #expect(rest == "line 1\nline 2\n")
    }

    @Test("encodes text that is not ASCII")
    func rawBodyLetters() throws {
        let content = String(repeating: "x", count: 50) + "é😀\nnaïve " + String(repeating: "日本語", count: 20)
        let body = try RawBody.data(["eol": "lf"], text: content)
        let (arguments, rest) = try split(body)
        #expect(arguments == .object(["eol": .string("lf")]))
        #expect(rest == content)
        #expect(body.count == #"{"eol":"lf"}"#.utf8.count + 1 + content.utf8.count)
    }

    @Test("handles empty text")
    func rawBodyEmpty() throws {
        let body = try RawBody.data([:], text: "")
        #expect(text(body) == "{}\n")
    }

    @Test("writes arguments of every kind, and nil as null")
    func arguments() throws {
        let missing: String? = nil
        let given: String? = "é/ü"
        let patch = ConfigPatch(set: [ConfigPatchSet(path: ["a", "b"], value: .null)], remove: [["c"]])
        let arguments: CoreArguments = [
            "count": 3, "given": given, "missing": missing, "nothing": nil, "patch": patch, "paths": ["/a", "/b"],
            "on": true,
        ]
        let json = text(try CoreJSON.encode(arguments))
        let expected = #"{"count":3,"given":"é/ü","missing":null,"nothing":null,"on":true,"#
            + #""patch":{"remove":[["c"]],"set":[{"path":["a","b"],"value":null}]},"paths":["/a","/b"]}"#
        #expect(json == expected)
    }

    @Test("reads and writes any JSON without a change")
    func anyValue() throws {
        let json = #"{"a":[1,-2.5,1700000000000],"b":{"c":null,"d":false,"é":"日本 \"x\""},"e":[],"f":{},"g":true}"#
        let value = try CoreJSON.decode(JSONValue.self, from: Data(json.utf8))
        #expect(value["b"]?["d"] == .bool(false))
        #expect(value["a"] == .array([.number(1), .number(-2.5), .number(1_700_000_000_000)]))
        #expect(text(try CoreJSON.encode(value)) == json)
    }

    @Test("knows every word of types.ts, and keeps one it does not know")
    func words() throws {
        let changes = ["added", "modified", "deleted", "renamed", "typechange", "untracked"]
        #expect(ChangeKind.known.map(\.word) == changes)
        let operations = ["none", "merge", "rebase", "cherryPick", "revert", "other"]
        #expect(OpKind.known.map(\.word) == operations)

        let kinds = try CoreJSON.decode([ChangeKind].self, from: Data(#"["renamed","teleported"]"#.utf8))
        #expect(kinds == [.renamed, .unknown("teleported")])
        #expect(text(try CoreJSON.encode(kinds)) == #"["renamed","teleported"]"#)
    }
}
