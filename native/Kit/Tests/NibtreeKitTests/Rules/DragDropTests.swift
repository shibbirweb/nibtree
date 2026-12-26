import Testing

@testable import NibtreeKit

/// The cases of `dragDrop.test.ts`; Finder's spots need no change here.
@Suite("Drops in the Files panel")
struct DragDropTests {
    @Test("follows the table that the core reads too; a name that is taken is the core's to find")
    func table() throws {
        let moves = try NameRules.read().moves
        #expect(moves.count > 5)
        for move in moves {
            let expected: DropCheck =
                switch move.result {
                case "noop": .nothingToDo
                case "intoItself": .intoItself
                default: .fine
                }
            #expect(DropCheck(move.sources.map(\.path), into: move.target, copies: false) == expected, "\(move.about)")
        }
    }

    @Test("allows moves and copies into another folder")
    func fine() {
        #expect(DropCheck(["/w/src/cart.ts", "/w/README.md"], into: "/w/lib", copies: false) == .fine)
        #expect(DropCheck(["/w/src"], into: "/w/lib", copies: true) == .fine)
    }

    @Test("refuses a folder into itself or a folder in it")
    func intoItself() {
        #expect(DropCheck(["/w/src"], into: "/w/src", copies: false) == .intoItself)
        #expect(DropCheck(["/w/src"], into: "/w/src/lib", copies: true) == .intoItself)
        #expect(DropCheck(["/w/src"], into: "/w/srcx", copies: false) == .fine)
    }

    @Test("a move to where all of them are does nothing, a copy there does")
    func nothing() {
        #expect(DropCheck(["/w/src/a.ts", "/w/src/b.ts"], into: "/w/src", copies: false) == .nothingToDo)
        #expect(DropCheck(["/w/src/a.ts", "/w/b.ts"], into: "/w/src", copies: false) == .fine)
        #expect(DropCheck(["/w/src/a.ts"], into: "/w/src", copies: true) == .fine)
        #expect(DropCheck([], into: "/w/src", copies: true) == .nothingToDo)
    }

    @Test("thousands of moved paths are found without a pass over each pair")
    func manyMoves() {
        let moves = (0..<5000).map { WorkspacePaths.Move(from: "/w/a/\($0) é", to: "/w/b/\($0) é") }
        let index = PathIndex(moves)
        let began = ContinuousClock.now
        for number in 0..<5000 {
            #expect(index.moved("/w/a/\(number) é/x.ts") == "/w/b/\(number) é/x.ts")
        }
        #expect(ContinuousClock.now - began < .seconds(10))
        #expect(index.moved("/w/a") == nil)
        #expect(index.moved("/w/a/1") == nil)
        #expect(index.moved("/w/a/1 e\u{301}") == nil)
        #expect(PathIndex(of: ["/w/a"]).holds("/w/a"))
        #expect(!PathIndex(of: ["/w/a"]).holds("/w/ab"))
    }
}
