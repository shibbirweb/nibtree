/// A row of the Navigation Bar as the screen draws it (`src/lib/navBar/navBarView.ts`).
public struct NavEntry: Hashable, Identifiable, Sendable {
    public enum Icon: Hashable, Sendable {
        case folder, repository, search
        /// By the type of the file.
        case file
    }

    public enum Tone: Hashable, Sendable {
        case file(FileTone)
        case ignored, search
    }

    static let searchId = "search everywhere"

    public let id: String
    public let name: MarkedText
    public let icon: Icon
    public let tone: Tone?
    /// It has a list of its own.
    public let isFolder: Bool
    /// The whole path.
    public let title: String?

    /// `isReady` is whether the folder was read. Without a match the one entry looks everywhere.
    static func all(
        _ rows: [NavRow], query: String, isReady: Bool, toneOf: (String) -> FileTone?
    ) -> [NavEntry] {
        let text = SettingValues.trimmed(query)
        if rows.isEmpty, !text.isEmpty, isReady {
            return [
                NavEntry(
                    id: searchId, name: MarkedText("Search everywhere for \"\(text)\""), icon: .search, tone: .search,
                    isFolder: false, title: nil)
            ]
        }
        return rows.map { row in
            let item = row.item
            let isFile = item.kind == .file
            var tone: Tone?
            if item.isIgnored {
                tone = .ignored
            } else if isFile {
                tone = toneOf(item.path).map { Tone.file($0) }
            }
            return NavEntry(
                id: item.path, name: row.name, icon: isFile ? .file : item.isRepository ? .repository : .folder,
                tone: tone, isFolder: !isFile, title: item.path)
        }
    }

    /// What a list says without entries.
    static func message(isLoading: Bool, error: String?, query: String, count: Int) -> String {
        if isLoading {
            return "Loading..."
        }
        return error ?? (count == 0 && SettingValues.trimmed(query).isEmpty ? "Empty folder" : "")
    }
}
