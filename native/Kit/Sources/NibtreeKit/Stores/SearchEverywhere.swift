import Observation

/// Search Everywhere while it is open (`src/lib/search/FileSearch.svelte`).
@MainActor
@Observable
public final class SearchEverywhere {
    public var query: String {
        didSet {
            if query != oldValue {
                selected = nil
                search.ask(query)
                show()
            }
        }
    }
    public private(set) var tab: SearchTab
    public private(set) var rows: [SearchPopupRow] = []
    /// The highlighted row; nil is the first one.
    public var selected: String?

    /// Double Shift opened it, which comes back to the tab it was left on.
    let isEverywhere: Bool
    private let recent: [SearchRow]
    private let search: FileSearch

    init(_ query: String, tab: SearchTab, isEverywhere: Bool, recent: [SearchRow], search: FileSearch) {
        self.query = query
        self.tab = tab
        self.isEverywhere = isEverywhere
        self.recent = recent
        self.search = search
        search.open { [weak self] in self?.show() }
        search.ask(query)
        show()
    }

    /// The rows on the screen answer a query with a text.
    private var hasQuery: Bool { !TypedPlace(search.answered).text.isEmpty }

    private func show() {
        let next = SearchPopupRow.rows(tab, hasQuery: hasQuery, recent: recent, files: search.results)
        if next != rows {
            rows = next
        }
    }

    public func switchTo(_ next: SearchTab) {
        guard next != tab, SearchTab.shown.contains(next) else {
            return
        }
        tab = next
        selected = nil
        show()
    }

    /// Tab is 1, Shift+Tab -1.
    public func step(_ step: Int) {
        switchTo(tab.stepped(step))
    }

    private var texts: SearchTexts {
        let index = search.index.map { index in
            FileSearchProgress(indexed: index.indexed, done: !search.isIndexing, truncated: index.truncated)
        }
        return SearchTexts(tab: tab, hasQuery: hasQuery, files: search.results, index: index, error: search.error)
    }

    public var status: String { texts.status }
    public var hasError: Bool { search.error != nil }
    public var capped: String? { texts.capped }
    public var emptyText: String { texts.empty }
    public var placeholder: String { SearchTexts.placeholder(tab) }

    /// The file a row opens and where, from what is typed now; nil when the popup stays.
    public func pick(_ row: SearchPopupRow) -> (path: String, place: TextPlace?)? {
        switch row {
        case .header: return nil
        case .file(let file, _): return (file.path, TypedPlace(query).place)
        case .more(let tab, _):
            switchTo(tab)
            return nil
        }
    }
}
