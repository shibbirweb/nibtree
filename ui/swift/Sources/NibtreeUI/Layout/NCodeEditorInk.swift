import AppKit
import NibtreeCode
import NibtreeTokens

/// How the letters of a live code editor look.
extension NCodeEditorStore {
    static func shade(_ color: CGColor) -> NSColor { NSColor(cgColor: color) ?? .textColor }

    /// Rows as high as the settings say, and tabs as wide as so many letters.
    static func paragraph(tabSize: Int) -> NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        let line = NCodeEditorLook.line
        style.minimumLineHeight = line.height
        style.maximumLineHeight = line.height
        style.tabStops = []
        // A hair less: letters may add up to just before a stop, and a tab there would have no width.
        style.defaultTabInterval = CGFloat(tabSize) * NCodePage.advance * 0.999_999
        return style
    }

    func attributes(_ ink: NCodeInk) -> [NSAttributedString.Key: Any] {
        if let known = looks[ink] {
            return known
        }
        let paragraph = looks.first?.value[.paragraphStyle] ?? Self.paragraph(tabSize: indent.tabSize)
        var attributes: [NSAttributedString.Key: Any] = [
            .font: NCodePage.font(ink),
            .foregroundColor: Self.shade(palette.cgColor(ink.tone.color)),
            .paragraphStyle: paragraph,
        ]
        if ink.underline {
            attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
        }
        looks[ink] = attributes
        return attributes
    }

    /// The letters keep their inks and get other fonts, rows or tabs. Every view stays where it is on its text. Most
    /// letters have one font, so this does not go over all pieces of a long text.
    func restyle(font isOtherFont: Bool) {
        let all = NSRange(location: 0, length: storage.length)
        onAll { $0.onhold?() }
        // Before the change: macOS lays out rows while it hears of it.
        onAll { $0.setRows() }
        looks = [:]
        let plain = attributes(.plain)
        storage.beginEditing()
        if isOtherFont {
            storage.addAttribute(.font, value: NCodePage.font(.plain), range: all)
            var start = 0
            while start < inks.count {
                guard let ink = inks[start], ink.bold || ink.italic else {
                    start += 1
                    continue
                }
                var stop = start + 1
                while stop < inks.count, let next = inks[stop], next.bold == ink.bold, next.italic == ink.italic {
                    stop += 1
                }
                storage.addAttribute(
                    .font, value: NCodePage.font(ink), range: NSRange(location: start, length: stop - start))
                start = stop
            }
        }
        if let paragraph = plain[.paragraphStyle] {
            storage.addAttribute(.paragraphStyle, value: paragraph, range: all)
        }
        storage.endEditing()
        onAll {
            $0.restyled()
            $0.onrelease?([], false)
        }
    }

    /// Other colors for the same inks.
    func recolor() {
        looks = [:]
        stamp += 1
        storage.beginEditing()
        var start = 0
        while start < inks.count {
            var stop = start + 1
            while stop < inks.count, inks[stop] == inks[start] {
                stop += 1
            }
            storage.addAttribute(
                .foregroundColor, value: Self.shade(palette.cgColor((inks[start] ?? .plain).tone.color)),
                range: NSRange(location: start, length: stop - start))
            start = stop
        }
        storage.endEditing()
    }
}

extension NCodeEditorText {
    /// The rows are as high as the settings say now.
    func setRows() {
        rowLine = NCodeEditorLook.line
        setter.line = rowLine
        setter.sign = folds.isEmpty ? 0 : NCodeEditorLook.foldSign
    }

    func restyled() {
        typingAttributes = store.attributes(.plain)
        if let room {
            fill(room)
        }
        onresize?()
        redraw()
    }
}
