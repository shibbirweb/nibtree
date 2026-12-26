import Foundation

/// Which icon a file name gets from an icon set (`static/file-icons/<set>/map.json`, `src/lib/fileIcons/iconMatch.ts`):
/// the whole name first, then the longest extension, so "app.spec.ts" tries "spec.ts" and then "ts".
public struct IconMap: Equatable, Sendable {
    /// For a file that nothing else matches.
    var file = ""
    var extensions: [String: String] = [:]
    var names: [String: String] = [:]
    /// Instead of those in a light theme.
    var lightExtensions: [String: String] = [:]
    var lightNames: [String: String] = [:]

    init() {}

    /// A damaged file gives plain icons, not an error.
    public init(json: Data) {
        self = (try? CoreJSON.decode(IconMap.self, from: json)) ?? IconMap()
    }

    func icon(for fileName: String, isLight: Bool) -> String {
        let name = fileName.lowercased()
        if let icon = (isLight ? lightNames[name] : nil) ?? names[name], !icon.isEmpty {
            return icon
        }
        for dot in name.utf8.indices where name.utf8[dot] == UInt8(ascii: ".") {
            let ending = String(name[name.utf8.index(after: dot)...])
            if let icon = (isLight ? lightExtensions[ending] : nil) ?? extensions[ending], !icon.isEmpty {
                return icon
            }
        }
        return file
    }

    /// Every icon it names.
    var icons: Set<String> {
        Set([file] + [extensions, names, lightExtensions, lightNames].flatMap(\.values))
    }
}

extension IconMap: Decodable {
    private enum Key: String, CodingKey {
        case file, extensions, names, lightExtensions, lightNames
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: Key.self)
        file = (try? values.decode(String.self, forKey: .file)) ?? ""
        extensions = Self.table(values, .extensions)
        names = Self.table(values, .names)
        lightExtensions = Self.table(values, .lightExtensions)
        lightNames = Self.table(values, .lightNames)
    }

    private static func table(_ values: KeyedDecodingContainer<Key>, _ key: Key) -> [String: String] {
        if let table = try? values.decode([String: String].self, forKey: key) {
            return table
        }
        // Something in it is no text: the rest still counts.
        return ((try? values.decode([String: JSONValue].self, forKey: key)) ?? [:]).compactMapValues(\.text)
    }
}

/// The colors of the Minimal set: the classes `fi-t-*` of its `minimal.css`.
public enum FileIconTone: String, CaseIterable, Sendable {
    case gray, blue, cyan, green, yellow, orange, red, purple, accent

    /// The color of the theme, by its name in `colors.css` without the dashes ("--term-blue" is "termBlue").
    public var token: String {
        switch self {
        case .gray: "textDim"
        case .blue: "termBlue"
        case .cyan: "termCyan"
        case .green: "success"
        case .yellow: "termYellow"
        case .orange: "warning"
        case .red: "danger"
        case .purple: "termMagenta"
        case .accent: "accent"
        }
    }
}

/// A file's icon in the set that is loaded.
public enum FileIcon: Hashable, Sendable {
    /// `material/<name>.svg`, in its own colors.
    case picture(String)
    /// `minimal/<glyph>.svg` as a mask for a color of the theme.
    case glyph(String, FileIconTone)

    /// Inside `static/file-icons`.
    public var path: String {
        switch self {
        case .picture(let name): "material/\(name).svg"
        case .glyph(let name, _): "minimal/\(name).svg"
        }
    }

    /// Nil for a map of no set. A name that could not be a file of the set gives the plain icon.
    init?(_ fileName: String, map: IconMap, of set: FileIconMode, isLight: Bool) {
        let icon = map.icon(for: fileName, isLight: isLight)
        switch set {
        case .off:
            return nil
        case .material:
            self = .picture(Self.isSafe(icon) ? icon : "file")
        case .minimal:
            let words = icon.split(separator: " ", omittingEmptySubsequences: false).map { String($0) }
            guard words.count >= 2, Self.isSafe(words[0]), Self.isSafe(words[1]) else {
                self = .glyph("file", .gray)
                return
            }
            self = .glyph(words[0], FileIconTone(rawValue: words[1]) ?? .gray)
        }
    }

    private static func isSafe(_ name: String) -> Bool {
        !name.isEmpty && name.utf8.allSatisfy { byte in
            switch byte {
            case UInt8(ascii: "a")...UInt8(ascii: "z"), UInt8(ascii: "A")...UInt8(ascii: "Z"),
                UInt8(ascii: "0")...UInt8(ascii: "9"), UInt8(ascii: "_"), UInt8(ascii: "."), UInt8(ascii: "-"):
                true
            default:
                false
            }
        }
    }
}
