/// A place that Back and Forward go to (`NavLocation` in `src/lib/stores/navHistory.ts`). Lines count from 0, and paths
/// are compared byte by byte.
public enum NavPlace: Hashable, Sendable {
    case file(File)
    case commit(Commit)
    case change(Change)

    /// A line of a file in a tab.
    public struct File: Hashable, Sendable {
        /// Absolute.
        public let path: PathKey
        public let line: Int

        public init(_ path: String, line: Int) {
            self.path = PathKey(path)
            self.line = line
        }
    }

    /// A commit in the Log, such as after a click on a blame note.
    public struct Commit: Hashable, Sendable {
        public let repoRoot: PathKey
        public let commitId: String
        /// The file whose diff was open, by its path in the repository.
        public let filePath: PathKey?
        /// In that diff.
        public let line: Int?
        /// The text of that line, to find it again when `line` is only a guess.
        public let lineText: String?

        public init(
            repoRoot: String, commitId: String, filePath: String? = nil, line: Int? = nil, lineText: String? = nil
        ) {
            self.repoRoot = PathKey(repoRoot)
            self.commitId = commitId
            self.filePath = filePath.map { PathKey($0) }
            self.line = line
            self.lineText = lineText
        }
    }

    /// The diff of a file in Changes.
    public struct Change: Hashable, Sendable {
        public let repoRoot: PathKey
        /// In the repository.
        public let path: PathKey
        public let area: ChangeArea
        /// On the right side.
        public let line: Int

        public init(repoRoot: String, path: String, area: ChangeArea, line: Int) {
            self.repoRoot = PathKey(repoRoot)
            self.path = PathKey(path)
            self.area = area
            self.line = line
        }
    }

    /// Moves shorter than this stay at the same place.
    static let jumpLines = 10

    /// Whether `next` only says better where this place is, and is no new one.
    func isSameSpot(as next: NavPlace) -> Bool {
        switch (self, next) {
        case (.file(let now), .file(let next)):
            now.path == next.path && abs(now.line - next.line) < Self.jumpLines
        case (.commit(let now), .commit(let next)):
            now.repoRoot == next.repoRoot && now.commitId == next.commitId
                && (now.filePath == next.filePath || now.filePath == nil || next.filePath == nil)
        case (.change(let now), .change(let next)):
            now.repoRoot == next.repoRoot && now.path == next.path && now.area == next.area
                && abs(now.line - next.line) < Self.jumpLines
        default: false
        }
    }

    /// The place once `next` was seen, which is the same spot. A commit without a file keeps the file that is known.
    func refined(by next: NavPlace) -> NavPlace {
        if case .commit(let now) = self, case .commit(let later) = next, later.filePath == nil, now.filePath != nil {
            return self
        }
        return next
    }

    func isIn(_ filePath: PathKey) -> Bool {
        if case .file(let file) = self { file.path == filePath } else { false }
    }
}
