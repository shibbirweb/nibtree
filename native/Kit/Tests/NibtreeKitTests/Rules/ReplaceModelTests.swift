import Foundation
import Testing

@testable import NibtreeKit

/// The cases of `replaceModel.test.ts`, and what is sent to the core.
@Suite("Words of Replace in Files")
struct ReplaceModelTests {
    private func skip(_ path: String, _ reason: ReplaceSkipReason) -> ReplaceSkippedFile {
        ReplaceSkippedFile(path: "/w/\(path)", relativePath: path, reason: reason, matches: 1)
    }

    @Test("asks with the counts")
    func question() {
        let count = Samples.outcome(("a.ts", 9), ("b/c.ts", 3), preview: true)
        let question = ReplaceWords.question(count, replacement: "basket")
        #expect(question?.title == "Replace All" && question?.confirmLabel == "Replace All")
        #expect(question?.isDanger == true)
        #expect(
            question?.message
                == "Replace 12 matches in 2 files? Files are written right away and cannot be undone here.")
        #expect(ReplaceWords.question(ReplaceOutcome(), replacement: "x") == nil)
    }

    @Test("says that matches are deleted, and what is skipped")
    func deletes() {
        var count = Samples.outcome(("a.ts", 1), preview: true)
        count.skipped = [skip("src/cart.ts", .unsaved)]
        #expect(
            ReplaceWords.question(count, replacement: "")?.message
                == "Replace 1 match in 1 file? The matches are deleted. Skipped 1 file with unsaved changes: cart.ts. "
                + "Files are written right away and cannot be undone here.")
        // Spaces are a replacement.
        #expect(ReplaceWords.question(count, replacement: " ")?.message.contains("deleted") == false)
    }

    @Test("a sentence for each reason, with a few names")
    func skipped() {
        let files = [
            skip("a.ts", .unsaved), skip("b.ts", .unsaved), skip("c.ts", .unsaved), skip("d/e.ts", .unsaved),
            skip("link.ts", .link), skip("ro.ts", .readOnly),
        ]
        #expect(
            ReplaceWords.skipped(files)
                == "Skipped 4 files with unsaved changes: a.ts, b.ts, c.ts and 1 more. "
                + "Skipped 1 symbolic link: link.ts. Skipped 1 read-only file: ro.ts.")
        #expect(ReplaceWords.skipped([]) == "")
        #expect(ReplaceWords.skipped([skip("x", .unknown("a")), skip("y", .unknown("b"))]) == "Skipped 2 files: x, y.")
    }

    @Test("tells what was replaced, skipped and failed")
    func summary() {
        let done = ReplaceWords.summary(Samples.outcome(("a.ts", 8), ("b.ts", 2), ("c.ts", 1), ("d.ts", 1)))
        #expect(done.kind == .success && done.title == "Replaced 12 matches in 4 files" && done.detail == nil)
        var stopped = Samples.outcome(("a.ts", 1))
        stopped.skipped = [skip("src/cart.ts", .unsaved)]
        stopped.failed = [ReplaceFailedFile(path: "/w/x.ts", relativePath: "x.ts", message: "Permission denied")]
        stopped.cancelled = true
        let note = ReplaceWords.summary(stopped)
        #expect(note.kind == .error)
        #expect(note.title == "Stopped after replacing 1 match in 1 file, 1 file failed")
        #expect(note.detail == "Skipped 1 file with unsaved changes: cart.ts. x.ts: Permission denied")
        stopped.failed = (1...5).map { ReplaceFailedFile(path: "/w/\($0)", relativePath: "\($0)", message: "No") }
        #expect(ReplaceWords.summary(stopped).detail?.hasSuffix("1: No 2: No 3: No And 2 more.") == true)
    }

    @Test("says why there is nothing to replace")
    func nothing() {
        var count = ReplaceOutcome()
        #expect(ReplaceWords.nothing(count) == "")
        count.skipped = [skip("a.ts", .unsaved)]
        #expect(ReplaceWords.nothing(count) == "Skipped 1 file with unsaved changes: a.ts.")
        count.error = "Invalid regular expression: x"
        #expect(ReplaceWords.nothing(count) == "Invalid regular expression: x")
    }

    @Test("every file is null and no file is an empty list")
    func target() throws {
        func sent(_ target: ReplaceTarget) throws -> JSONValue? {
            let request = ReplaceRequest(
                query: "a", options: TextSearchOptions(regex: true), replacement: " ", target: target,
                skipPaths: ["/w/b"], preview: true)
            let json = try CoreJSON.decode(JSONValue.self, from: CoreJSON.encode(request))
            #expect(json["options"]?["regex"] == .bool(true) && json["options"]?["matchCase"] == .bool(false))
            #expect(json["replacement"] == .string(" ") && json["preview"] == .bool(true))
            #expect(json["skipPaths"] == .array([.string("/w/b")]))
            return json["filePaths"]
        }
        #expect(try sent(.everyFile) == .null)
        #expect(try sent(.files([])) == .array([]))
        #expect(try sent(.files(["/w/a"])) == .array([.string("/w/a")]))
    }
}
