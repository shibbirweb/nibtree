import Foundation

/// Paths as the disk has them: without links on the way, as the core writes the workspace folders.
enum RealPath {
    /// Nil for what is not there.
    static func of(_ path: String) -> String? {
        guard let found = realpath(path, nil) else {
            return nil
        }
        defer { free(found) }
        return String(cString: found)
    }

    /// The same for an entry that is not there yet: its folders without links, as far as they are.
    static func ofPlace(_ path: String) -> String {
        if let real = of(path) {
            return real
        }
        let (name, _) = FilePath.split(path)
        return name.isEmpty ? path : WorkspacePaths.join(ofPlace(FilePath.parent(of: path)), name)
    }

    static func isLink(_ path: String) -> Bool {
        look(at: path).map { $0.st_mode & S_IFMT == S_IFLNK } ?? false
    }

    /// Whether a file is one of these entries or lies in one, by what they are on disk: neither a link on the way nor
    /// another spelling of a name hides it.
    static func isInside(_ entryPaths: [String], _ filePath: String) -> Bool {
        let entries = Set(entryPaths.compactMap { identity(of: of($0) ?? $0) })
        guard !entries.isEmpty, var path = of(filePath) else {
            return false
        }
        while true {
            if let identity = identity(of: path), entries.contains(identity) {
                return true
            }
            guard path != "/" else {
                return false
            }
            path = FilePath.parent(of: path)
        }
    }

    private struct Identity: Hashable {
        let volume: UInt64
        let file: UInt64
    }

    private static func identity(of path: String) -> Identity? {
        look(at: path).map { found in
            Identity(volume: UInt64(truncatingIfNeeded: found.st_dev), file: UInt64(truncatingIfNeeded: found.st_ino))
        }
    }

    /// At the entry itself, not at what a link leads to.
    private static func look(at path: String) -> stat? {
        var found = stat()
        return lstat(path, &found) == 0 ? found : nil
    }
}
