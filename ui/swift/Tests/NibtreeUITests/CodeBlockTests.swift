import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// CodeBlock.svelte's lines (`white-space: pre`), its boxes and when it scrolls.
@Suite("CodeBlock")
@MainActor
struct CodeBlockTests {
    private func look(
        _ text: String, _ variant: NCodeBlock.Variant = .output, maxHeight: NCodeHeight = .none
    ) -> NCodeBlockLook {
        NCodeBlockLook(text: text, variant: variant, maxHeight: maxHeight)
    }

    private func near(_ value: CGFloat, _ expected: CGFloat) -> Bool {
        abs(value - expected) < 0.02
    }

    private func rows(_ count: Int) -> String {
        Array(repeating: "row", count: count).joined(separator: "\n")
    }

    @Test("newlines make lines, a last one adds none, and an empty text has none")
    func lines() {
        #expect(NCodeLines.split("a\n\nb", tabSize: 8) == ["a", "", "b"])
        #expect(NCodeLines.split("a\n", tabSize: 8) == ["a"])
        #expect(NCodeLines.split("\n", tabSize: 8) == [""])
        #expect(NCodeLines.split("", tabSize: 8) == [])
    }

    @Test("Windows newlines cut lines too")
    func windowsLines() {
        #expect(NCodeLines.split("a\r\nb\r\n", tabSize: 8) == ["a", "b"])
    }

    @Test("a tab goes to the next tab stop")
    func tabs() {
        #expect(NCodeLines.expandTabs("\ta", tabSize: 4) == "    a")
        #expect(NCodeLines.expandTabs("ab\tc", tabSize: 4) == "ab  c")
        #expect(NCodeLines.expandTabs("abcd\te", tabSize: 4) == "abcd    e")
        #expect(look("\ta", .preview).lines == ["    a"])
        #expect(look("\ta", .output).lines == ["        a"])
    }

    @Test("an output is its lines at the token's height, its padding and the line on its left")
    func outputSize() {
        let block = look("one\ntwo")
        let size = block.boxSize(width: nil)
        #expect(near(size.height, 2 * GMCodeBlockTokens.lineHeight + 2 * GMCodeBlockTokens.paddingY))
        #expect(
            near(
                size.width,
                block.words(room: nil).width + 2 * GMCodeBlockTokens.paddingX + GMBorderWidth.thick))
        #expect(block.boxSize(width: 300).width == 300)
    }

    @Test("an empty block is its padding and border only")
    func empty() {
        #expect(near(look("", .detail).boxSize(width: 200).height, 0))
        #expect(near(look("", .command).boxSize(width: 200).height, 2 * (GMCodeBlockTokens.paddingY + 1)))
    }

    @Test("a command wraps in its box, a word too long for a line too; an output's line stays whole")
    func wrapping() {
        let long = String(repeating: "a1", count: 60)
        let command = look(long, .command)
        #expect(command.words(room: 200).lines.count > 1)
        #expect(!command.overflows(command.boxSize(width: 220)))
        let output = look(long)
        #expect(output.words(room: 200).lines.count == 1)
        #expect(output.overflows(output.boxSize(width: 220)))
    }

    @Test("a block stops growing at its height and scrolls past it")
    func heights() {
        let tall = look(rows(60), maxHeight: .small)
        #expect(tall.boxSize(width: 300).height == GMCodeHeight.small)
        #expect(tall.overflows(tall.boxSize(width: 300)))
        let short = look(rows(3), maxHeight: .small)
        #expect(!short.overflows(short.boxSize(width: 300)))
        let free = look(rows(60))
        #expect(!free.overflows(free.boxSize(width: 300)))
    }

    @Test("a prompt has a height of its own, which maxHeight replaces")
    func promptHeight() {
        #expect(look(rows(60), .prompt).boxSize(width: 300).height == GMCodeBlockTokens.promptMaxHeight)
        #expect(look(rows(60), .prompt, maxHeight: .medium).boxSize(width: 300).height == GMCodeHeight.medium)
    }
}
