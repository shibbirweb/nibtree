import Foundation

/// A file over its matching lines.
public struct TextFileRow: Hashable, Sendable {
    let id: String
    /// Absolute.
    public let path: String
    public let name: String
    /// The folder below the workspace folder, led by that one's name when there are several.
    public let folder: String
    /// Its lines with a match.
    public let count: Int
}

public struct TextLineRow: Hashable, Sendable {
    let id: String
    /// Absolute.
    public let path: String
    public let line: Int
    /// Of the first match in the whole line, of which `text` may be a part.
    public let column: Int
    public let text: MarkedText

    public var place: TextPlace { TextPlace(line: line, column: column) }
}

/// What a search in the files found so far (`src/lib/search/textSearchModel.ts`).
struct TextResults: Sendable {
    /// Fewer letters match nearly every line. The core does not look for them either.
    static let shortest = 2

    /// Files with their lines. New ones only come at the end.
    private(set) var rows: [SearchPopupRow] = []
    /// Lines with a match.
    private(set) var matches = 0
    private(set) var filesMatched = 0
    private(set) var filesSearched = 0
    /// The search stopped at its limit.
    private(set) var hasMore = false
    private(set) var error: String?
    private var paths: Set<PathKey> = []

    init(error: String? = nil) {
        self.error = error
    }

    /// Long enough, counted in code points as the core does.
    static func isSearchable(_ query: String) -> Bool {
        query.unicodeScalars.count >= shortest
    }

    mutating func add(_ batch: TextSearchBatch, in folders: [WorkspaceFolder]) {
        for file in batch.files where paths.insert(PathKey(file.path)).inserted {
            let parts = FilePath.split(file.relativePath)
            // Two spellings of an accent are the same `String`, but two files.
            let id = "\(file.path.utf8.count):\(file.path)"
            let lead = [WorkspaceFolder.shownName(of: file.root, in: folders), parts.directory]
            rows.append(
                .textFile(
                    TextFileRow(
                        id: "tf:\(id)", path: file.path, name: parts.name,
                        folder: lead.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "/"),
                        count: file.lines.count)))
            for line in file.lines {
                rows.append(
                    .textLine(
                        TextLineRow(
                            id: "tl:\(line.line):\(id)", path: file.path, line: line.line, column: line.column,
                            text: MarkedText(line.text, unitRanges: line.ranges))))
            }
        }
        (matches, filesMatched, filesSearched) = (batch.matches, batch.filesMatched, batch.filesSearched)
        (hasMore, error) = (batch.more, batch.error)
    }

    func status(isRunning: Bool) -> String {
        if let error {
            return error
        }
        let found = "\(CountWords.label(matches, .match)) in \(CountWords.label(filesMatched, .file))"
        if isRunning {
            return matches > 0 ? "Searching... \(found)" : "Searching..."
        }
        if hasMore {
            return "Showing the first \(found)"
        }
        return matches > 0 ? found : ""
    }
}

/// The numbers of text searches, replaces and what stops them. The core goes by the highest one it saw, so they grow,
/// also over a start of the app.
@MainActor
enum SearchNumbers {
    private static var last = 0

    static func next(at now: Date = Date()) -> Int {
        last = next(after: last, at: now)
        return last
    }

    nonisolated static func next(after last: Int, at now: Date) -> Int {
        max(last + 1, Int(now.timeIntervalSince1970 * 1000) * 1000)
    }
}
