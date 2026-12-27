/// A file that was shown in the editor (`src/lib/stores/recentFiles.ts`).
public struct RecentFile: Sendable {
    /// Absolute.
    public let filePath: String
    /// Someone changed it here since it joined the list.
    public var isEdited: Bool

    var key: PathKey { PathKey(filePath) }
}

extension RecentFile: Equatable {
    /// Two spellings of an accent are two files, but one `String`.
    public static func == (first: RecentFile, second: RecentFile) -> Bool {
        first.isEdited == second.isEdited && first.key == second.key
    }
}

/// The files of one workspace, the one shown last first. Only files are in it: a terminal, a commit or a text that was
/// never saved never joins.
public struct RecentFileList: Equatable, Sendable, SavedForWorkspace {
    static let mostFiles = 50

    public private(set) var files: [RecentFile] = []

    public var isEmpty: Bool { files.isEmpty }
    public var paths: [String] { files.map(\.filePath) }

    init(_ files: [RecentFile] = []) {
        self.files = files
    }

    /// The file is on the screen: it goes to the top.
    mutating func touch(_ filePath: String, most: Int = Self.mostFiles) {
        let key = PathKey(filePath)
        guard TabKind.isFile(filePath), files.first?.key != key else {
            return
        }
        let isEdited = files.first { $0.key == key }?.isEdited ?? false
        files.removeAll { $0.key == key }
        put(RecentFile(filePath: filePath, isEdited: isEdited), most)
    }

    /// The file has edits. It stays where it is; one that is not in the list goes to the top.
    mutating func markEdited(_ filePath: String, most: Int = Self.mostFiles) {
        guard TabKind.isFile(filePath) else {
            return
        }
        if let index = files.firstIndex(where: { $0.key == PathKey(filePath) }) {
            files[index].isEdited = true
        } else {
            put(RecentFile(filePath: filePath, isEdited: true), most)
        }
    }

    private mutating func put(_ file: RecentFile, _ most: Int) {
        files = Array(([file] + files).prefix(most))
    }

    mutating func remove(_ filePath: String) {
        files.removeAll { $0.key == PathKey(filePath) }
    }

    // MARK: The file

    /// Nil without a file in it that can be used.
    init?(reading json: JSONValue?) {
        var seen: Set<PathKey> = []
        for entry in json?.items ?? [] where files.count < Self.mostFiles {
            guard let filePath = entry["filePath"]?.text, TabSession.isSavable(filePath), TabKind.isFile(filePath),
                seen.insert(PathKey(filePath)).inserted
            else {
                continue
            }
            files.append(RecentFile(filePath: filePath, isEdited: entry["edited"] == .bool(true)))
        }
        if files.isEmpty {
            return nil
        }
    }

    var json: JSONValue {
        .array(
            files.map { file -> JSONValue in
                .object(["filePath": .string(file.filePath), "edited": .bool(file.isEdited)])
            })
    }
}

/// The recent files of the workspaces that were open last.
typealias RecentFileLists = ByWorkspace<RecentFileList>

/// The rows of the Recent Files popup (`src/lib/recentFiles/recentFilesModel.ts`).
enum RecentFileRows {
    /// In the order of the list, also while something is typed.
    static func rows(
        _ files: [RecentFile], in folders: [WorkspaceFolder], query: String, editedOnly: Bool
    ) -> [SearchRow] {
        let kept = files.filter { $0.isEdited || !editedOnly }
        let rows = SearchRow.rows(of: kept.map(\.filePath), in: folders)
        let text = SettingValues.trimmed(query)
        return text.isEmpty ? rows : rows.compactMap { $0.matching(text)?.row }
    }

    /// The row that is highlighted first: the file before the one on the screen, so that the key and Return go back to
    /// it. While something is typed the first one.
    static func start(_ rows: [SearchRow], shown: String?, query: String) -> SearchRow? {
        if SettingValues.trimmed(query).isEmpty, rows.count > 1, let shown, WorkspacePaths.isSame(rows[0].path, shown) {
            return rows[1]
        }
        return rows.first
    }
}
