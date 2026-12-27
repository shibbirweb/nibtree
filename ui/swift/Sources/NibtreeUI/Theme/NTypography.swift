import AppKit
import NibtreeTokens
import SwiftUI

/// Fonts from the typography tokens. The UI font is the system font (the tokens' `-apple-system`); the code font is
/// the first installed family of the mono list (JetBrains Mono, then Menlo...), like the web app's CSS font stack, or
/// of the list people set (`use`).
/// AppKit fonts are cached: they are asked for on every draw.
public enum NTypography {
    /// The families of code, the first installed one is used.
    @MainActor private(set) static var codeNames = GMFontFamilyMono.names

    /// The first family of `codeNames` that is installed, or nil for the system monospaced design.
    @MainActor public private(set) static var monoFamily = installedFamily(of: codeNames)

    /// The size of words without a size of their own (`--ui-size`). Set on the main actor, where views are made.
    nonisolated(unsafe) public private(set) static var uiSize = GMFontSize.ui

    /// How code is set beside its family.
    @MainActor private(set) static var code = NCodeFont()

    @MainActor
    static func replace(codeNames names: [String], uiSize size: CGFloat, code: NCodeFont) {
        self.code = code
        codeNames = names
        monoFamily = installedFamily(of: names)
        uiSize = size
        fonts = [:]
    }

    /// CSS names a family in any case, and WebKit's `monospace` is Menlo.
    @MainActor
    private static func installedFamily(of names: [String]) -> String? {
        let families = NSFontManager.shared.availableFontFamilies.map { ($0.lowercased(), $0) }
        let installed = Dictionary(families, uniquingKeysWith: { first, _ in first })
        return names.lazy.compactMap { installed[$0 == "monospace" ? "menlo" : $0.lowercased()] }.first
    }

    /// One font: a size, a weight, italic or not and whether it is the code font, or a family named by data (a font
    /// pick).
    public struct FontKey: Hashable, Sendable {
        public let size: CGFloat
        public let weight: Font.Weight
        public let mono: Bool
        public let family: String?
        public let italic: Bool
        /// Any CSS weight of the code font, in place of `weight`.
        let face: Int?

        public init(
            _ style: GMTextStyle, size: CGFloat? = nil, weight: Font.Weight? = nil, mono: Bool = false,
            family: String? = nil, italic: Bool = false
        ) {
            self.init(style, size: size, weight: weight, mono: mono, family: family, italic: italic, face: nil)
        }

        init(
            _ style: GMTextStyle, size: CGFloat? = nil, weight: Font.Weight? = nil, mono: Bool = false,
            family: String? = nil, italic: Bool = false, face: Int?
        ) {
            self.face = face
            let isCode = style.family.first == GMFontFamilyMono.names.first
            // A style of the interface's size takes the one people set; `NText` gives its own, as ui/web's Text does.
            self.size = size ?? (style.size == GMFontSize.ui && !isCode ? NTypography.uiSize : style.size)
            self.weight = weight ?? style.weight
            self.mono = mono || isCode
            self.family = family
            self.italic = italic
        }
    }

    /// The SwiftUI font of a key: exactly the AppKit font below, so drawing and measuring agree.
    @MainActor
    public static func font(_ key: FontKey) -> Font {
        Font(nsFont(key) as CTFont)
    }

    @MainActor private static var fonts: [FontKey: NSFont] = [:]

    /// The AppKit font of a key. The system font is a variable font, and CSS weights are exact points on its weight
    /// axis (600 for semibold), where AppKit's named weights sit a little apart (590): set the axis to the CSS weight
    /// so letters are as wide as in WebKit.
    @MainActor
    public static func nsFont(_ key: FontKey) -> NSFont {
        if let font = fonts[key] {
            return font
        }
        let weight = appKitWeights[key.weight] ?? .regular
        let font: NSFont
        if let face = key.face {
            font = NSampleFont.font(family: nil, size: key.size, weight: face, ligatures: true)
        } else if let named = key.family.flatMap({ familyFont($0, size: key.size, weight: weight) }) {
            font = named
        } else if key.mono, let family = monoFamily, let named = codeFace(family, size: key.size) {
            font = weight >= .semibold ? NSFontManager.shared.convert(named, toHaveTrait: .boldFontMask) : named
        } else if key.mono {
            font = NSFont.monospacedSystemFont(ofSize: key.size, weight: weight)
        } else {
            font = cssWeighted(NSFont.systemFont(ofSize: key.size, weight: weight), weight: key.weight)
        }
        let shown = key.italic ? italic(font) : font
        fonts[key] = shown
        return shown
    }

    @MainActor
    private static func codeFace(_ family: String, size: CGFloat) -> NSFont? {
        NSFont(name: family, size: size)
            ?? NSFontManager.shared.font(withFamily: family, traits: [], weight: 5, size: size)
    }

    /// The font's italic face (the system font has real ones, as WebKit's `font-style: italic` uses), its weight kept.
    private static func italic(_ font: NSFont) -> NSFont {
        let descriptor = font.fontDescriptor.withSymbolicTraits(font.fontDescriptor.symbolicTraits.union(.italic))
        return NSFont(descriptor: descriptor, size: font.pointSize) ?? font
    }

    /// The first installed family of a CSS `font-family` list such as `"JetBrains Mono", monospace`.
    private static func familyFont(_ list: String, size: CGFloat, weight: NSFont.Weight) -> NSFont? {
        let bold = weight >= .semibold ? 9 : 5
        return families(in: list).lazy
            .compactMap { NSFontManager.shared.font(withFamily: $0, traits: [], weight: bold, size: size) }
            .first
    }

    private static let appKitWeights: [Font.Weight: NSFont.Weight] = [
        .regular: .regular, .medium: .medium, .semibold: .semibold, .bold: .bold, .black: .black,
    ]

    /// The CSS weights of the typography tokens (fontWeight in ui/design-tokens), and 900 for CSS `bolder` in words
    /// that are bold already.
    private static let cssWeights: [Font.Weight: Double] = [
        .regular: 400, .medium: 500, .semibold: 600, .bold: 700, .black: 900,
    ]

    private static let weightAxis = NSNumber(value: 0x7767_6874)  // 'wght'

    private static func cssWeighted(_ font: NSFont, weight: Font.Weight) -> NSFont {
        guard let css = cssWeights[weight] else {
            return font
        }
        var variation = (CTFontCopyVariation(font as CTFont) as? [NSNumber: Any]) ?? [:]
        variation[weightAxis] = css
        let attribute = NSFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String)
        let descriptor = font.fontDescriptor.addingAttributes([attribute: variation])
        return NSFont(descriptor: descriptor, size: font.pointSize) ?? font
    }

    /// Draws text without macOS font smoothing, the way the web app does (`-webkit-font-smoothing: antialiased`), so
    /// glyphs have the same weight in both. Call once at launch, before anything draws.
    @MainActor
    public static func matchWebTextRendering() {
        UserDefaults.standard.set(0, forKey: "AppleFontSmoothing")
    }
}
