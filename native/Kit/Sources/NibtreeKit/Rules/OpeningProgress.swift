import Foundation

/// The words shown while a folder opens, and when it cannot: `src/lib/stores/openingProgress.ts`.
public enum OpeningProgress {
    public struct Failure: Equatable, Sendable {
        public let title: String
        public let detail: String
    }

    /// The last part of a path: "/work/acme" becomes "acme".
    public static func baseName(_ folderPath: String) -> String {
        FilePath.split(FilePath.withoutTrailingSlashes(folderPath)).name.nonEmpty ?? folderPath
    }

    /// "Opening acme", or "Opening 3 folders" for a workspace.
    public static func title(folderPaths: [String]) -> String {
        guard folderPaths.count == 1 else {
            return "Opening \(folderPaths.count) folders"
        }
        return "Opening \(baseName(folderPaths[0]))"
    }

    /// The status bar while statuses load: "Reading changes 2 of 5".
    public static func loadingChanges(done: Int, total: Int) -> String {
        total == 1 ? "Reading changes" : "Reading changes \(min(done + 1, total)) of \(total)"
    }

    /// Why a folder did not open: the folder in the title, the full path with the error below it. The path is left out
    /// when the error already names it.
    public static func failure(folderPaths: [String], message: String) -> Failure {
        let reason = message.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty ?? "Unknown error"
        if folderPaths.count == 1 {
            let folderPath = folderPaths[0]
            return Failure(
                title: "Could not open \(baseName(folderPath))",
                detail: reason.contains(folderPath) ? reason : "\(folderPath)\n\(reason)")
        }
        return Failure(
            title: folderPaths.isEmpty
                ? "Could not open the workspace" : "Could not open \(folderPaths.count) folders",
            detail: (folderPaths + [reason]).joined(separator: "\n"))
    }
}

extension String {
    /// Nil when there is nothing in it.
    var nonEmpty: String? { isEmpty ? nil : self }
}
