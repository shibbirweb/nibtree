/// A find bar's text fields.
public enum NFindField: Hashable, Sendable {
    case find, replace
}

/// The find bar's tooltips, with their keys (from the command runtime, never typed by hand); nil keeps the plain name.
public struct NFindBarTitles: Equatable, Sendable {
    public var previous: String?
    public var next: String?
    public var selectAll: String?
    public var replace: String?
    public var replaceAll: String?
    public var exclude: String?
    public var close: String?
    public var showReplace: String?

    public init(
        previous: String? = nil, next: String? = nil, selectAll: String? = nil, replace: String? = nil,
        replaceAll: String? = nil, exclude: String? = nil, close: String? = nil, showReplace: String? = nil
    ) {
        self.previous = previous
        self.next = next
        self.selectAll = selectAll
        self.replace = replace
        self.replaceAll = replaceAll
        self.exclude = exclude
        self.close = close
        self.showReplace = showReplace
    }
}

/// The find bar's words and its own keys (ui/web logic/findBar.ts).
enum NFindBarLogic {
    enum Action: Equatable, Sendable {
        case next, previous, close
    }

    /// "2 of 5", "No results" with a query, nothing without one.
    static func counter(query: String, current: Int, total: Int) -> String {
        guard !query.isEmpty else {
            return ""
        }
        return total == 0 ? "No results" : "\(current) of \(total)"
    }

    /// Return goes to the next match, Shift+Return the previous, Escape closes; anything else is not the bar's, nor
    /// is a key that composes text with an input method.
    static func action(_ key: NCrumbKey?, shift: Bool, composing: Bool) -> Action? {
        guard !composing else {
            return nil
        }
        switch key {
        case .enter: return shift ? .previous : .next
        case .escape: return .close
        default: return nil
        }
    }
}

/// What the pointer can be on in a find bar.
enum NFindBarPart: Hashable, Sendable {
    case showReplace, previous, next, selectAll, close, replace, replaceAll, exclude
    case field(NFindField)
}
