/// CSS `font-family` lists as the settings keep them (`normalizeFontFamily` in `settingsData.ts`).
public enum FontFamilies {
    /// JetBrains Mono when it is installed, else the usual code fonts of macOS and Windows.
    public static let usual = "'JetBrains Mono', Menlo, Monaco, 'Cascadia Mono', Consolas, 'Courier New', monospace"
    /// Earlier defaults, read as today's so a saved copy of one does not count as a font someone picked.
    private static let usualBefore = ["'JetBrains Mono', Menlo, Monaco, 'Courier New', monospace"]

    /// A list as someone typed it, without characters that could end a CSS value and without a family twice, and with
    /// `monospace` in it. An empty one gives the usual list.
    public static func cleaned(_ list: String) -> String {
        let dropped = ";{}<>\\".unicodeScalars
        let typed = SettingValues.trimmed(
            String(String.UnicodeScalarView(list.unicodeScalars.filter { !dropped.contains($0) })))
        guard !typed.isEmpty else {
            return usual
        }
        var seen: Set<String> = []
        var families = String(decoding: typed.utf16.prefix(200), as: UTF16.self)
            .split(separator: ",", omittingEmptySubsequences: false)
            .map { SettingValues.trimmed(String($0)) }
            .filter { family in
                // Picking a font puts it in front of the usual list, which may name it already.
                let key = family.filter { $0 != "\"" && $0 != "'" }.lowercased()
                return !key.isEmpty && seen.insert(key).inserted
            }
        if !families.contains(where: { $0.lowercased() == "monospace" }) {
            families.append("monospace")
        }
        return families.joined(separator: ", ")
    }

    static func editor(_ value: JSONValue) -> String? {
        value.text.map { usualBefore.contains($0) ? usual : cleaned($0) }
    }

    /// An empty list means the editor's font.
    static func terminal(_ value: JSONValue) -> String? {
        value.text.map { SettingValues.trimmed($0).isEmpty ? "" : cleaned($0) }
    }

    private static let weightNames = [
        100: "Thin", 200: "ExtraLight", 300: "Light", 400: "Regular", 500: "Medium", 600: "SemiBold", 700: "Bold",
        800: "ExtraBold", 900: "Black",
    ]

    /// A weight's style name, such as "Light" for 300.
    public static func weightName(_ weight: Int) -> String {
        weightNames[weight] ?? "\(weight)"
    }
}
