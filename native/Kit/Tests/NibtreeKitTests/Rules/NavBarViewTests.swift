import Testing

@testable import NibtreeKit

/// The cases of `src/lib/navBar/navBarView.test.ts`. How a crumb looks is the app's.
@Suite("Navigation Bar rows")
struct NavBarViewTests {
    private func rows() -> [NavRow] {
        var items = NavItem.all(in: "/w", Samples.entries("src/", "cart.ts", "dist/"))
        items[2].isIgnored = true
        items[0].isRepository = true
        return NavRow.rows(items, query: "")
    }

    @Test("folders lead on, files have their git color and ignored entries are faint")
    func entries() {
        let entries = NavEntry.all(rows(), query: "", isReady: true) { _ in .modified }
        #expect(entries.map(\.isFolder) == [true, false, true])
        #expect(entries.map(\.tone) == [nil, .file(.modified), .ignored])
        #expect(entries.map(\.icon) == [.repository, .file, .folder])
        #expect(entries.map(\.title) == ["/w/src", "/w/cart.ts", "/w/dist"])
    }

    @Test("without a match the one row looks everywhere, but not before the folder is read")
    func searching() {
        let entries = NavEntry.all([], query: " zz ", isReady: true) { _ in nil }
        #expect(entries.map(\.id) == [NavEntry.searchId])
        #expect(entries.map(\.name.text) == [#"Search everywhere for "zz""#])
        #expect(NavEntry.all([], query: "zz", isReady: false) { _ in nil }.isEmpty)
        #expect(NavEntry.all([], query: " ", isReady: true) { _ in nil }.isEmpty)
    }

    @Test("an empty list says why")
    func messages() {
        let message = { (isLoading: Bool, error: String?, query: String) in
            NavEntry.message(isLoading: isLoading, error: error, query: query, count: 0)
        }
        #expect(message(true, nil, "") == "Loading...")
        #expect(message(false, "Denied", "") == "Denied")
        #expect(message(false, nil, "") == "Empty folder")
        #expect(message(false, nil, "zz") == "")
    }
}
