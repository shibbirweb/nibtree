/// Paths as the core writes them, with "/" between the parts. They are cut at bytes: in a `String` a "/" that an
/// accent follows is another character.
public enum FilePath {
    private static let slash = UInt8(ascii: "/")

    /// "src/lib/api.ts" as "api.ts" in "src/lib".
    public static func split(_ filePath: String) -> (name: String, directory: String) {
        guard let cut = filePath.utf8.lastIndex(of: slash) else {
            return (filePath, "")
        }
        return (String(filePath[filePath.utf8.index(after: cut)...]), String(filePath[..<cut]))
    }

    static func withoutTrailingSlashes(_ path: String) -> String {
        guard let last = path.utf8.lastIndex(where: { $0 != slash }) else {
            return ""
        }
        return String(path[...last])
    }

    /// A folder given on the command line, made absolute.
    static func absolute(_ path: String, in workingFolder: String) -> String {
        if path.utf8.first == slash {
            return path
        }
        return "\(withoutTrailingSlashes(workingFolder))/\(path)"
    }
}
