/// What Replace in Files does right now.
enum ReplacePhase: Sendable {
    /// For the question.
    case counting
    case writing

    var status: String {
        switch self {
        case .counting: "Counting matches..."
        case .writing: "Replacing..."
        }
    }
}

/// The words of Replace in Files (`src/lib/search/replaceModel.ts`).
enum ReplaceWords {
    private static let mostNames = 3

    private static func names(_ filePaths: [String]) -> String {
        let shown = filePaths.prefix(mostNames).map { FilePath.split($0).name }.joined(separator: ", ")
        let rest = filePaths.count - mostNames
        return rest > 0 ? "\(shown) and \(rest) more" : shown
    }

    private static func words(_ reason: ReplaceSkipReason, _ count: Int) -> String {
        let words: (one: String, more: String) =
            switch reason {
            case .unsaved: ("file with unsaved changes", "files with unsaved changes")
            case .link: ("symbolic link", "symbolic links")
            case .readOnly: ("read-only file", "read-only files")
            case .unknown: ("file", "files")
            }
        return "\(CountWords.number(count)) \(count == 1 ? words.one : words.more)"
    }

    /// A sentence for each reason: "Skipped 1 file with unsaved changes: cart.ts."
    static func skipped(_ files: [ReplaceSkippedFile]) -> String {
        let known = ReplaceSkipReason.known
        let others = files.map(\.reason).filter { !known.contains($0) }
        let reasons = known + others.prefix(1)
        return reasons.compactMap { reason -> String? in
            let paths = files.filter { file in
                file.reason == reason || (!known.contains(reason) && !known.contains(file.reason))
            }.map(\.relativePath)
            return paths.isEmpty ? nil : "Skipped \(words(reason, paths.count)): \(names(paths))."
        }.joined(separator: " ")
    }

    private static func amount(_ outcome: ReplaceOutcome) -> String {
        "\(CountWords.label(outcome.replacements, .match)) in \(CountWords.label(outcome.files.count, .file))"
    }

    /// The question before anything is written, from the count; nil when there is nothing to replace.
    static func question(_ count: ReplaceOutcome, replacement: String) -> ConfirmQuestion? {
        guard count.replacements > 0 else {
            return nil
        }
        let parts = [
            "Replace \(amount(count))?", replacement.isEmpty ? "The matches are deleted." : "", skipped(count.skipped),
            "Files are written right away and cannot be undone here.",
        ]
        return ConfirmQuestion(
            title: "Replace All", message: parts.filter { !$0.isEmpty }.joined(separator: " "),
            confirmLabel: "Replace All", isDanger: true)
    }

    /// Why there is nothing to replace.
    static func nothing(_ count: ReplaceOutcome) -> String {
        count.error ?? skipped(count.skipped)
    }

    /// What is told once the files are written.
    static func summary(_ outcome: ReplaceOutcome) -> WorkspaceNote {
        var title = (outcome.cancelled ? "Stopped after replacing " : "Replaced ") + amount(outcome)
        var details = [skipped(outcome.skipped)].filter { !$0.isEmpty }
        let failed = outcome.failed
        if !failed.isEmpty {
            title += ", \(CountWords.label(failed.count, .file)) failed"
            details += failed.prefix(mostNames).map { "\(FilePath.split($0.relativePath).name): \($0.message)" }
            if failed.count > mostNames {
                details.append("And \(failed.count - mostNames) more.")
            }
        }
        return WorkspaceNote(
            failed.isEmpty ? .success : .error, title, detail: details.isEmpty ? nil : details.joined(separator: " "))
    }
}
