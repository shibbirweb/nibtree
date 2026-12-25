import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// patchLines.ts's kinds, PatchView.svelte's rows and box, and when it scrolls.
@Suite("PatchView")
@MainActor
struct PatchViewTests {
    private func look(_ patch: String, note: String = "") -> NPatchViewLook {
        NPatchViewLook(lines: NPatchLines.split(patch), note: note)
    }

    private func near(_ value: CGFloat, _ expected: CGFloat) -> Bool {
        abs(value - expected) < 0.02
    }

    private func rows(_ count: Int) -> String {
        Array(repeating: "+row", count: count).joined(separator: "\n")
    }

    @Test("file headers are told from removed and added lines")
    func fileHeaders() {
        #expect(NPatchLines.kind("--- a/cart.ts") == .file)
        #expect(NPatchLines.kind("+++ b/cart.ts") == .file)
        #expect(NPatchLines.kind("diff --git a/cart.ts b/cart.ts") == .file)
        #expect(NPatchLines.kind("rename from basket.ts") == .file)
        #expect(NPatchLines.kind("-const tax = 0.2;") == .deleted)
        #expect(NPatchLines.kind("+const tax = 0.25;") == .added)
        #expect(NPatchLines.kind("--x") == .deleted)
    }

    @Test("hunk headers and context")
    func hunkHeaders() {
        #expect(NPatchLines.kind("@@ -1,3 +1,3 @@ export") == .hunk)
        #expect(NPatchLines.kind(" unchanged") == .context)
        #expect(NPatchLines.kind("") == .context)
    }

    @Test("a sign with an accent after it still counts")
    func accents() {
        #expect(NPatchLines.kind("+\u{301}a") == .added)
        #expect(NPatchLines.kind("-\u{301}a") == .deleted)
    }

    @Test("a patch splits without an empty last line")
    func split() {
        #expect(NPatchLines.split("@@ -1 +1 @@\n-a\n+b\n").map(\.kind) == [.hunk, .deleted, .added])
        #expect(NPatchLines.split("").isEmpty)
        #expect(NPatchLines.split("\n") == [NPatchLine(.context, "")])
        #expect(NPatchLines.split("-a\r\n+b\r\n").map(\.kind) == [.deleted, .added])
    }

    @Test("a removed line that starts with -- inside a hunk is removed, not a header")
    func dashesInHunk() {
        let patch = [
            "diff --git a/src/a.ts b/src/a.ts", "--- a/src/a.ts", "+++ b/src/a.ts", "@@ -2,2 +2,2 @@", " keep", "-old",
            "+new", "--- not a header inside a hunk", "diff --git a/src/b.ts b/src/b.ts", "--- a/src/b.ts", "",
        ].joined(separator: "\n")
        let kinds: [NPatchLine.Kind] = [
            .file, .file, .file, .hunk, .context, .deleted, .added, .deleted, .file, .file,
        ]
        #expect(NPatchLines.split(patch).map(\.kind) == kinds)
    }

    @Test("rows hold the texts as drawn, then the web's empty line and the note as a hunk line")
    func drawnRows() {
        let look = look("+\ta\r\n", note: "cut short")
        #expect(look.rows.map(\.text) == ["+       a", "", "cut short"])
        #expect(look.rows.map(\.kind) == [.added, .context, .hunk])
        #expect(self.look("").rows.map(\.text) == [""])
        #expect(self.look("+a").spoken == "+a")
    }

    @Test("an empty line keeps its row, and a text with newlines makes one row for each")
    func rowsPerLine() {
        let look = NPatchViewLook(lines: [NPatchLine(.context, ""), NPatchLine(.added, "+a\n long")], note: "")
        #expect(look.rows.map(\.text) == ["", "+a", " long", ""])
        #expect(look.rows[1].width == look.rows[2].width)
    }

    @Test("the box is its rows and its padding, or the room on offer")
    func size() {
        let line = GMFontSize.code * GMPatchViewTokens.lineHeight
        #expect(near(look("").boxSize(width: 300, height: nil).height, line + 12))
        #expect(near(look(rows(2)).boxSize(width: 300, height: nil).height, 3 * line + 12))
        #expect(look(rows(2)).boxSize(width: 300, height: 500) == CGSize(width: 300, height: 500))
        #expect(near(look("+row").boxSize(width: nil, height: nil).width, 4 * NCodePage.advance + 24))
    }

    @Test("rows too tall or too wide for the box scroll")
    func overflow() {
        #expect(!look(rows(3)).overflows(CGSize(width: 300, height: 100)))
        #expect(look(rows(30)).overflows(CGSize(width: 300, height: 100)))
        #expect(look(String(repeating: "wide ", count: 40)).overflows(CGSize(width: 300, height: 100)))
    }

    @Test("chunks hold every row once")
    func chunks() {
        #expect(look(rows(450)).chunks == [0..<200, 200..<400, 400..<451])
        #expect(look("").chunks == [0..<1])
    }

    @Test("a stack keeps to its room around a patch longer than it, and to the patch when none is set")
    func inStack() {
        let stack = NStack(gap: .none) { NPatchView(patch: rows(40), label: "Patch") }
        let line = GMFontSize.code * GMPatchViewTokens.lineHeight
        let room = CGSize(width: 300, height: 100)
        #expect(near(NSHostingController(rootView: stack).sizeThatFits(in: room).height, 100))
        let free = NSHostingController(rootView: stack.fixedSize(horizontal: false, vertical: true))
        #expect(near(free.sizeThatFits(in: room).height, 41 * line + 12))
    }
}
