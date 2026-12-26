import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// The fonts people set (`NTypography.use`). Every test puts the tokens' own back before it lets the main actor go, so
/// no other test sees them.
@Suite("Font settings")
@MainActor
struct FontSettingsTests {
    private final class Log: @unchecked Sendable {
        var changes = 0
    }

    private let code = NTypography.FontKey(GMTextStyles.code)

    private func width(_ view: some View) -> CGFloat {
        NSHostingController(rootView: view.fixedSize()).sizeThatFits(in: CGSize(width: 900, height: 90)).width
    }

    @Test("code takes the first installed family of the list, in any case, and Menlo for monospace")
    func families() {
        defer { NTypography.use(codeFont: nil) }
        let usual = NTypography.monoFamily
        NTypography.use(codeFont: "'No Such Font', \"courier new\", Menlo, monospace")
        #expect(NTypography.monoFamily == "Courier New")
        #expect(NTypography.nsFont(code).familyName == "Courier New")
        #expect(NSampleFont.font(family: nil, size: 13, weight: 400, ligatures: true).familyName == "Courier New")
        NTypography.use(codeFont: "'No Such Font', monospace")
        #expect(NTypography.monoFamily == "Menlo")
        NTypography.use(codeFont: "'No Such Font'")
        #expect(NTypography.monoFamily == nil)
        NTypography.use(codeFont: nil)
        #expect(NTypography.monoFamily == usual)
    }

    @Test("what was measured with the font before is measured again")
    func measures() {
        defer { NTypography.use(codeFont: nil) }
        NTypography.use(codeFont: "Menlo")
        let (width, advance) = (NTextMetrics.width(of: "0123", font: code, kerning: 0), NCodePage.advance)
        let line = NTextMetrics.lineBox(code, lineHeight: nil)
        let terminal = NTerminalMetrics(fontSize: 13, ligatures: false).advance
        NTypography.use(codeFont: "'Times New Roman'")
        #expect(NTextMetrics.width(of: "0123", font: code, kerning: 0) != width)
        #expect(NTextMetrics.lineBox(code, lineHeight: nil) != line)
        #expect(NCodePage.advance != advance)
        #expect(NTerminalMetrics(fontSize: 13, ligatures: false).advance != terminal)
    }

    @Test("a view that measured words is made again and its palette is another one, only when something changed")
    func follows() {
        defer { NTypography.use(codeFont: nil) }
        let log = Log()
        let version = NFontSettings.shared.version
        withObservationTracking {
            _ = NTextMetrics.lineBox(code, lineHeight: nil)
        } onChange: {
            log.changes += 1
        }
        NTypography.use(codeFont: nil)
        #expect(log.changes == 0)
        #expect(NFontSettings.shared.version == version)
        NTypography.use(codeFont: "'Courier New'")
        #expect(log.changes == 1)
        let before = Palette(themeId: "dusk", fallbackDark: true, fonts: version)
        let after = Palette(themeId: "dusk", fallbackDark: true, fonts: NFontSettings.shared.version)
        #expect(before != after)
        #expect(before == Palette(themeId: "dusk", fallbackDark: true, fonts: version))
    }

    @Test("the interface's size is for words without a size of their own, as on the web")
    func interfaceSize() {
        defer { NTypography.use(codeFont: nil) }
        let button = { width(NButton("Commit and Push") {}) }
        let small = { width(NButton("Commit and Push", size: .small) {}) }
        let text = { width(NText("Commit and Push")) }
        let before = (button: button(), small: small(), text: text())
        NTypography.use(codeFont: nil, uiSize: 16)
        #expect(NTypography.FontKey(GMTextStyles.body).size == 16)
        #expect(NTypography.FontKey(GMTextStyles.hint).size == GMTextStyles.hint.size)
        #expect(code.size == GMTextStyles.code.size)
        #expect(button() > before.button)
        #expect(small() == before.small)
        #expect(text() == before.text)
        #expect(NMarkdownView.Variant.document.pageFace.size == 17)
        #expect(NMarkdownView.Variant.notes.pageFace.size == GMFontSize.ui)
    }
}
