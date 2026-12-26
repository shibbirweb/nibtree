/// Names typed for New File, New Folder and Rename (`src/lib/views/files/fileNames.ts`). The core checks them again;
/// here the question only explains a problem before the button is pressed. Both follow `nameRules.cases.json`.
public struct FileNames: Sendable {
    /// File systems limit one name to 255 bytes, not characters.
    static let mostBytes = 255

    /// A new entry may be "folder/file.ts": the folders on the way are created.
    var isNested: Bool
    /// The names in the folder.
    var taken: Set<String>
    /// The folder as the message names it.
    var folderLabel: String
    /// The name that is being changed, which may stay as it is.
    var current: String?
    /// macOS takes "Cart.ts" and "cart.ts" for one name.
    var ignoresCase = false

    /// Why a text cannot be the name, or nil.
    func problem(with text: String) -> String? {
        let name = SettingValues.trimmed(text)
        if name.isEmpty {
            return "Enter a name"
        }
        if name == current {
            return nil
        }
        // At bytes: in a `String` a "/" that an accent follows is another character.
        let parts = name.utf8.split(separator: UInt8(ascii: "/"), omittingEmptySubsequences: false)
            .map { String(decoding: $0, as: UTF8.self) }
        if !isNested, parts.count > 1 {
            return "A name cannot contain /"
        }
        if parts.contains(where: { SettingValues.trimmed($0).isEmpty }) {
            return "Each part between slashes needs a name"
        }
        if let problem = parts.lazy.compactMap({ Self.problem(withPart: $0) }).first {
            return problem
        }
        // "lib/x.ts" may go into a "lib" that is there; only a whole name can be taken.
        return parts.count == 1 ? takenName(name).map { "\($0) already exists in \(folderLabel)" } : nil
    }

    private static func problem(withPart part: String) -> String? {
        if part == "." || part == ".." {
            return "\"\(part)\" is not a valid name"
        }
        if part.utf8.contains(0) {
            return "A name cannot contain a null character"
        }
        return part.utf8.count > mostBytes ? "The name is too long" : nil
    }

    /// The entry that a name would clash with. Another case of the current name is a rename.
    private func takenName(_ name: String) -> String? {
        if taken.contains(name) {
            return name
        }
        guard ignoresCase else {
            return nil
        }
        let folded = name.lowercased()
        return taken.first { $0 != current && $0.lowercased() == folded }
    }

    /// What Rename selects at first, in UTF-16 units: the name without its extension, all of it for a folder or a dot
    /// file.
    static func selection(in name: String, isDir: Bool) -> Range<Int> {
        let units = Array(name.utf16)
        guard !isDir, let dot = units.lastIndex(of: 0x2E), dot > 0 else {
            return 0..<units.count
        }
        return 0..<dot
    }

    /// "a.ts, b.ts and 3 more", for messages about many entries.
    static func list(_ paths: [String]) -> String {
        let names = paths.prefix(5).map { FilePath.split($0).name }.joined(separator: ", ")
        return paths.count > 5 ? "\(names) and \(paths.count - 5) more" : names
    }
}
