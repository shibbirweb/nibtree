/// The pages of the welcome screen's sidebar (`src/lib/views/Welcome.svelte`).
public enum WelcomePage: String, CaseIterable, Decodable, Sendable {
    case projects, customize, learn

    public var title: String {
        switch self {
        case .projects: "Projects"
        case .customize: "Customize"
        case .learn: "Learn"
        }
    }
}

/// A key the search field of the welcome screen offers before it uses it.
public enum WelcomeKey: Sendable {
    case up, down, home, end, enter, backspace, delete
}

/// What such a key does to the list of recent projects.
public enum WelcomeEffect: Equatable, Sendable {
    /// Picks the row with this index.
    case pick(Int)
    case open(inNewWindow: Bool)
    case remove
}

/// The welcome screen's project list: one list of recent workspaces and folders, each with the letters of its name,
/// filtered by the search field and walked with the arrow keys (`src/lib/views/welcomeModel.ts`). Its color is
/// `ProjectColor.of(entry.id)`.
public enum WelcomeList {
    /// Two letters for a project's tile: the first ones of its first two words, or the first two of a single word.
    public static func projectInitials(_ name: String) -> String {
        let words = nameWords(name)
        guard let first = words.first else {
            return "?"
        }
        var letters = String.UnicodeScalarView()
        if words.count == 1 {
            letters.append(contentsOf: first.prefix(2))
        } else {
            letters.append(contentsOf: words.prefix(2).compactMap(\.first))
        }
        return String(letters).uppercased()
    }

    /// The words of a name: split at spaces, dashes, underscores, dots, commas and pluses, and where a capital follows
    /// a small letter or a digit. They are Unicode's own characters, as the current app counts them.
    private static func nameWords(_ name: String) -> [[Unicode.Scalar]] {
        var words: [[Unicode.Scalar]] = [[]]
        var last: Unicode.Scalar?
        for scalar in name.unicodeScalars {
            if isBetweenWords(scalar) {
                words.append([])
            } else {
                if let last, isSmallOrDigit(last), ("A"..."Z").contains(scalar) {
                    words.append([])
                }
                words[words.count - 1].append(scalar)
            }
            last = scalar
        }
        return words.filter { word in word.contains { isLetterOrNumber($0) } }
    }

    private static func isBetweenWords(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar {
        case "-", "_", ".", ",", "+": true
        default: scalar.properties.isWhitespace
        }
    }

    private static func isSmallOrDigit(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar {
        case "a"..."z", "0"..."9": true
        default: false
        }
    }

    private static func isLetterOrNumber(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.properties.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter, .decimalNumber,
            .letterNumber, .otherNumber:
            true
        default: false
        }
    }

    /// The paths an entry stands for, for Copy Path.
    public static func entryPaths(_ entry: RecentEntry) -> [String] {
        entry.content.workspaceFile.map { [$0] } ?? entry.content.folderPaths
    }

    /// The dim line under the name: where it is, with the home folder as "~".
    public static func entrySubtitle(_ entry: RecentEntry) -> String {
        entryPaths(entry).map(FilePath.short).joined(separator: ", ")
    }

    /// The entries with every word of `query` in the name or a path, whatever the case. An empty one keeps them all.
    public static func filterEntries(_ entries: [RecentEntry], by query: String) -> [RecentEntry] {
        entries.filter { entry in
            SearchWords.isIn(([entry.label] + entryPaths(entry)).joined(separator: "\n"), query)
        }
    }

    /// The row the arrow keys, Home and End move to; nil for any other key and for an empty list.
    public static func moveSelection(from index: Int, by key: WelcomeKey, count: Int) -> Int? {
        guard count > 0 else {
            return nil
        }
        return switch key {
        case .down: min(count - 1, index + 1)
        case .up: max(0, index - 1)
        case .home: 0
        case .end: count - 1
        case .enter, .backspace, .delete: nil
        }
    }

    /// What a key does in the search field; nil leaves it to the text. Home and End move the caret once there is a
    /// text, and only an empty search removes a project.
    public static func effect(
        of key: WelcomeKey, command: Bool = false, control: Bool = false, at index: Int, of count: Int, query: String
    ) -> WelcomeEffect? {
        switch key {
        case .up, .down:
            return moveSelection(from: index, by: key, count: count).map { .pick($0) }
        case .home, .end:
            return query.isEmpty ? moveSelection(from: index, by: key, count: count).map { .pick($0) } : nil
        case .enter:
            return index < count ? .open(inNewWindow: command || control) : nil
        case .delete:
            return query.isEmpty && index < count ? .remove : nil
        case .backspace:
            return command && query.isEmpty && index < count ? .remove : nil
        }
    }

    /// The words of a page, to find a scene's `waitFor`.
    public static func shownWords(_ state: WindowState, page: WelcomePage, query: String) -> [String] {
        switch page {
        case .projects:
            let entries = RecentEntry.all(state, besides: nil)
            guard !entries.isEmpty else {
                return ["Welcome to Nibtree"]
            }
            let shown = filterEntries(entries, by: query)
            return shown.isEmpty ? [nothingMatches(query)] : shown.map(\.label)
        case .customize: return ["Customize", "Rounded panels"]
        case .learn: return ["Learn", "Documentation"]
        }
    }

    public static func nothingMatches(_ query: String) -> String {
        "No recent project matches \"\(query)\"."
    }
}
