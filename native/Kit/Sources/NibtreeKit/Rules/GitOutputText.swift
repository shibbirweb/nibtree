/// One `<flag> <summary> <from> -> <to>` line of git fetch or push.
public struct RefUpdate: Hashable, Sendable {
    /// " " fast-forward, "+" forced, "*" new, "-" deleted, "t" tag moved, "!" rejected, "=" unchanged.
    public let flag: String
    /// a1b2c3d..e4f5g6h, or a bracketed word such as [new branch] or [deleted].
    public let summary: String
    public let from: String
    public let to: String
    /// git's words in parentheses, such as (fetch first).
    public let reason: String?

    /// What it says in a list of facts; nil for a ref that did not change.
    var fact: String? {
        switch flag {
        case "*":
            let kind = ["branch", "tag", "ref"].first { summary.contains("[new \($0)]") }
            return "New \(kind ?? "ref") \(to)"
        case "-": return "Deleted \(to)"
        case "+": return "\(to): \(summary) (forced)"
        case "t": return "Moved tag \(to)"
        case "!": return "Rejected \(to)" + (reason.map { " (\($0))" } ?? "")
        case "=": return nil
        default: return "\(to): \(summary)"
        }
    }
}

/// Reads what git printed (the first half of `src/lib/notifications/gitReport.ts`).
public enum GitOutputText {
    /// Ref lines shown before "and N more".
    public static let mostRefLines = 6

    /// Progress such as "Rebasing (1/2)" ends in a carriage return, not in a new line.
    private static func lines(_ output: String) -> [Substring] {
        output.split(omittingEmptySubsequences: false) { $0 == "\n" || $0 == "\r" || $0 == "\r\n" }
    }

    public static func refUpdates(_ output: String) -> [RefUpdate] {
        let pattern =
            #/ ([ +*\-t!=]) (\S+(?: \S+)?\]|\S+)\s+(\S+)\s+->\s+(\S+)(?:\s+\((.+)\))?\s*/#
        return lines(output).compactMap { line in
            guard let match = line.wholeMatch(of: pattern) else {
                return nil
            }
            return RefUpdate(
                flag: String(match.1), summary: String(match.2), from: String(match.3), to: String(match.4),
                reason: match.5.map { String($0) })
        }
    }

    /// Whether git said there was nothing to do.
    public static func isUpToDate(_ output: String) -> Bool {
        let pattern = #/Already up to date\.?|Everything up-to-date|Current branch \S+ is up to date\.?/#
        return lines(output).contains { $0.wholeMatch(of: pattern) != nil }
    }

    /// The upstream that git set up for a branch.
    static func trackedUpstream(_ text: some StringProtocol) -> String? {
        String(text).firstMatch(of: #/set up to track '([^']+)'/#).map { String($0.1) }
    }

    /// The lines worth keeping, one fact each; nil when git said nothing useful.
    public static func summary(_ output: String) -> String? {
        let updates = refUpdates(output).compactMap(\.fact)
        var facts = Array(updates.prefix(mostRefLines))
        if updates.count > mostRefLines {
            facts.append("and \(updates.count - mostRefLines) more")
        }
        for line in lines(output) {
            if let fact = readFact( SettingValues.trimmed(String(line)), after: facts) {
                facts.append(fact)
            }
        }
        return facts.isEmpty ? nil : facts.joined(separator: "\n")
    }

    private static func readFact(_ line: String, after facts: [String]) -> String? {
        if let commit = line.wholeMatch(of: #/\[(\S+)(?: \([^)]*\))? ([0-9a-f]{7,40})\] (.+)/#) {
            return "\(commit.2.prefix(7)) \(commit.3)"
        }
        if let updating = line.wholeMatch(of: #/Updating ([0-9a-f]+\.\.[0-9a-f]+)/#) {
            // A pull's fetch line usually shows the same range already.
            let range = String(updating.1)
            return facts.contains { $0.contains(range) } ? nil : range
        }
        if line == "Fast-forward" {
            return line
        }
        if line.hasPrefix("Merge made by") {
            return "Made a merge commit"
        }
        if line.hasPrefix("Successfully rebased") {
            return "Rebased"
        }
        if line.prefixMatch(of: #/\d+ files? changed/#) != nil {
            return line
        }
        return trackedUpstream(line).map { "Tracks \($0)" }
    }
}
