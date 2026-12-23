import AppKit
import CoreText
import NibtreeTokens

/// The font a user's settings name: a CSS `font-family` list, any CSS weight from 100 to 900 and ligatures on or off.
/// `NTypography` has only the tokens' four weights; a sample shows the very face the setting picks.
@MainActor
enum NSampleFont {
    private nonisolated static let weightAxis = 0x7767_6874  // 'wght'
    private nonisolated static let os2Table: CTFontTableTag = 0x4F53_2F32  // 'OS/2'

    static func font(family: String?, size: CGFloat, weight: Int, ligatures: Bool) -> NSFont {
        let list = family?.split(separator: ",").map(String.init) ?? GMFontFamilyMono.names
        let names = list.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "\"' ")) }
        let found =
            names.lazy.compactMap { named($0, size: size, weight: weight) }.first
            ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        return ligatures ? found : withoutLigatures(found)
    }

    /// One name of the list, or nil when no such family is installed.
    private static func named(_ name: String, size: CGFloat, weight: Int) -> NSFont? {
        switch name {
        case "monospace":
            return named("Menlo", size: size, weight: weight)
        case "-apple-system", "system-ui", "BlinkMacSystemFont":
            return onAxis(NSFont.systemFont(ofSize: size), weight: weight)
        default:
            break
        }
        let faces = (NSFontManager.shared.availableMembers(ofFontFamily: name) ?? []).compactMap { member -> NSFont? in
            guard member.count > 3, let face = member[0] as? String, let traits = member[3] as? NSNumber,
                NSFontTraitMask(rawValue: traits.uintValue).isDisjoint(with: [.italicFontMask, .condensedFontMask])
            else {
                return nil
            }
            return NSFont(name: face, size: size)
        }
        guard let first = faces.first else {
            return nil
        }
        if let variable = onAxis(first, weight: weight) {
            return variable
        }
        let weights = faces.map(cssWeight)
        return nearest(weights, to: weight).flatMap { weights.firstIndex(of: $0) }.map { faces[$0] } ?? first
    }

    /// A variable font at the CSS weight, or nil for a font without a weight axis.
    private static func onAxis(_ font: NSFont, weight: Int) -> NSFont? {
        let axes = CTFontCopyVariationAxes(font as CTFont) as? [[String: Any]] ?? []
        guard
            let axis = axes.first(where: {
                ($0[kCTFontVariationAxisIdentifierKey as String] as? NSNumber)?.intValue == weightAxis
            }), let least = axis[kCTFontVariationAxisMinimumValueKey as String] as? NSNumber,
            let most = axis[kCTFontVariationAxisMaximumValueKey as String] as? NSNumber
        else {
            return nil
        }
        var variation = (CTFontCopyVariation(font as CTFont) as? [NSNumber: Any]) ?? [:]
        variation[NSNumber(value: weightAxis)] = min(max(Double(weight), least.doubleValue), most.doubleValue)
        let attribute = NSFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String)
        let descriptor = font.fontDescriptor.addingAttributes([attribute: variation])
        return NSFont(descriptor: descriptor, size: font.pointSize)
    }

    /// The face's CSS weight, from the font file's OS/2 table (`usWeightClass`).
    private static func cssWeight(_ font: NSFont) -> Int {
        if let table = CTFontCopyTable(font as CTFont, os2Table, []) as Data?, table.count > 5 {
            return Int(table[4]) << 8 | Int(table[5])
        }
        return font.fontDescriptor.symbolicTraits.contains(.bold) ? 700 : 400
    }

    /// CSS font matching: the weight itself, else lighter faces first for a light text and heavier first for a bold
    /// one; 400 to 500 look up to 500 before going lighter.
    nonisolated static func nearest(_ weights: [Int], to wanted: Int) -> Int? {
        if weights.contains(wanted) {
            return wanted
        }
        let below = weights.filter { $0 < wanted }.max()
        let above = weights.filter { $0 > wanted }.min()
        if (400...500).contains(wanted), let above, above <= 500 {
            return above
        }
        return wanted <= 500 ? below ?? above : above ?? below
    }

    /// `font-variant-ligatures: none` with `"liga" 0, "calt" 0`.
    private static func withoutLigatures(_ font: NSFont) -> NSFont {
        let tag = NSFontDescriptor.FeatureKey(rawValue: kCTFontOpenTypeFeatureTag as String)
        let value = NSFontDescriptor.FeatureKey(rawValue: kCTFontOpenTypeFeatureValue as String)
        let off: [[NSFontDescriptor.FeatureKey: Any]] = ["liga", "clig", "calt"].map { [tag: $0, value: 0] }
        let descriptor = font.fontDescriptor.addingAttributes([.featureSettings: off])
        return NSFont(descriptor: descriptor, size: font.pointSize) ?? font
    }
}
