import Testing

@testable import NibtreeKit

/// The cases of `src/lib/mcp/args.test.ts`, without the ones of Windows paths, and whole numbers as doubles.
@Suite("Arguments of the MCP tools")
struct McpArgsTests {
    private func arguments(_ values: [String: JSONValue]) -> McpArguments {
        McpArguments(.object(values))
    }

    private func problem(_ work: () throws -> Void) -> String {
        do {
            try work()
            return "no error"
        } catch {
            return (error as? McpToolError)?.message ?? "\(error)"
        }
    }

    @Test("anything but an object is no arguments")
    func shapes() {
        #expect(arguments(["a": .number(1)])["a"] == .number(1))
        for json in [JSONValue.null, .array([.number(1)]), .string("text")] {
            #expect(McpArguments(json)["a"] == nil)
        }
        #expect(McpArguments(nil)["a"] == nil)
    }

    @Test("texts that are there and not empty")
    func texts() throws {
        #expect(try arguments(["name": .string("x")]).neededText("name") == "x")
        #expect(problem { _ = try arguments([:]).neededText("name") } == "\"name\" is required")
        #expect(problem { _ = try arguments(["name": .string("")]).neededText("name") } == "\"name\" is required")
        #expect(problem { _ = try arguments(["name": .number(3)]).neededText("name") } == "\"name\" must be a string")
        #expect(
            problem { _ = try arguments(["name": .string("abcd")]).neededText("name", most: 3) }
                == "\"name\" is longer than 3 characters")
    }

    @Test("whole numbers and their range")
    func numbers() throws {
        #expect(try arguments([:]).whole("line", in: 1...10) == nil)
        #expect(try arguments(["line": .null]).whole("line", in: 1...10) == nil)
        #expect(try arguments(["line": .number(3.0)]).whole("line", in: 1...10) == 3)
        for bad in [JSONValue.number(3.5), .string("4"), .bool(true), .number(.infinity)] {
            #expect(
                problem { _ = try arguments(["line": bad]).whole("line", in: 1...10) }
                    == "\"line\" must be a whole number")
        }
        for bad in [0.0, 11, -1, 1e300] {
            #expect(
                problem { _ = try arguments(["line": .number(bad)]).whole("line", in: 1...10) }
                    == "\"line\" must be between 1 and 10")
        }
        #expect(problem { _ = try arguments([:]).neededWhole("line", in: 1...10) } == "\"line\" is required")
    }

    @Test("switches and choices")
    func choices() throws {
        #expect(try arguments(["visible": .bool(false)]).flag("visible") == false)
        #expect(
            problem { _ = try arguments(["visible": .string("no")]).flag("visible") }
                == "\"visible\" must be true or false")
        let words = ["editor", "split"]
        #expect(try arguments(["mode": .string("split")]).word("mode", of: words) == "split")
        #expect(try arguments([:]).word("mode", of: words) == nil)
        #expect(
            problem { _ = try arguments(["mode": .string("wide")]).word("mode", of: words) }
                == "\"mode\" must be one of: editor, split")
        #expect(
            problem { _ = try arguments([:]).neededWord("mode", of: words) }
                == "\"mode\" is required (one of: editor, split)")
    }

    @Test("clean absolute paths")
    func paths() throws {
        let cases = [
            ("/Users/me/project/", "/Users/me/project"), ("/Users//me", "/Users/me"), ("/", "/"),
            ("/a/b.txt", "/a/b.txt"), ("/repo/..hidden", "/repo/..hidden"), ("/w/größe 日本", "/w/größe 日本"),
        ]
        for (given, wanted) in cases {
            #expect(try arguments(["filePath": .string(given)]).neededPath("filePath") == wanted)
        }
        for given in ["relative/file", "C:\\repo", "/repo/\0x", "~/x"] {
            #expect(
                problem { _ = try arguments(["filePath": .string(given)]).neededPath("filePath") }
                    == "\"filePath\" must be an absolute path")
        }
        for given in ["/repo/../etc/passwd", "/repo/./file", "/repo/.."] {
            #expect(
                problem { _ = try arguments(["filePath": .string(given)]).neededPath("filePath") }
                    == "\"filePath\" must not contain \".\" or \"..\" parts")
        }
        #expect(try arguments([:]).path("folderPath") == nil)
        #expect(try arguments(["folderPath": .string("")]).path("folderPath") == nil)
    }

    @Test("lists of paths, each once")
    func lists() throws {
        let list = { (paths: [String]) in self.arguments(["paths": .texts(paths)]) }
        #expect(try list(["/a/b", "/a/b/", "/a/c"]).neededPaths("paths") == ["/a/b", "/a/c"])
        #expect(problem { _ = try arguments([:]).neededPaths("paths") } == "\"paths\" is required")
        for bad in [JSONValue.string("/a"), .array([.number(1)]), .array([.string("")])] {
            #expect(
                problem { _ = try arguments(["paths": bad]).neededPaths("paths") }
                    == "\"paths\" must be a list of absolute paths")
        }
        #expect(problem { _ = try list([]).neededPaths("paths") } == "\"paths\" needs at least one path")
        #expect(problem { _ = try list(["a/b"]).neededPaths("paths") } == "\"paths\" must be an absolute path")
        let tooMany = (0...McpTools.mostPaths).map { "/a/\($0)" }
        #expect(problem { _ = try list(tooMany).neededPaths("paths") } == "\"paths\" takes at most 1000 paths")
    }

    @Test("a long text is cut and says so, and no character is cut in half")
    func cutting() {
        #expect(McpArguments.capped("hello", at: 10) == (text: "hello", isCut: false))
        #expect(McpArguments.capped("hello", at: 3) == (text: "hel", isCut: true))
        #expect(McpArguments.capped("a🌳b", at: 2) == (text: "a", isCut: true))
        #expect(McpArguments.capped("a🌳b", at: 3) == (text: "a🌳", isCut: true))
    }
}
