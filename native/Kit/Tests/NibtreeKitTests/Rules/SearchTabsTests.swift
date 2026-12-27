import Testing

@testable import NibtreeKit

/// The cases of `searchTabs.test.ts`.
@Suite("Tabs of Search Everywhere")
struct SearchTabsTests {
    @Test("Tab goes round")
    func steps() {
        #expect(SearchTab.shown == [.all, .classes, .files, .symbols, .text])
        #expect(SearchTab.all.stepped(1) == .classes)
        #expect(SearchTab.text.stepped(1) == .all)
        #expect(SearchTab.all.stepped(-1) == .text)
        #expect(SearchTab.symbols.stepped(-1) == .files)
    }

    @Test("a tab asks for what it shows")
    func sources() {
        #expect(SearchTab.shown.filter(\.usesSymbols) == [.all, .classes, .symbols])
        #expect(SearchTab.shown.filter(\.usesFiles) == [.all, .files])
        #expect(SearchTab.all.scopes == [.classes, .members])
        #expect(SearchTab.symbols.scopes == [.all])
        #expect(SearchTab.text.scopes.isEmpty)
    }

    @Test("the keys of a tab go to it")
    func commands() {
        #expect(SearchTab(for: .searchFiles) == .files)
        #expect(SearchTab(for: .editGoToFile) == .files)
        #expect(SearchTab(for: .editGoToClass) == .classes)
        #expect(SearchTab(for: .editGoToSymbol) == .symbols)
        #expect(SearchTab(for: .editReplaceInFiles) == .text)
        #expect(SearchTab(for: .viewCommandPalette) == nil)
        #expect(SearchTab(for: .viewSidebar) == nil)
    }

    @Test("a short selection of one line is looked for")
    func selection() {
        #expect(SearchTab.query(ofSelection: "calculateTotal") == "calculateTotal")
        #expect(SearchTab.query(ofSelection: "cart total") == "cart total")
        let long = String(repeating: "x", count: SearchTab.longestSelection)
        #expect(SearchTab.query(ofSelection: long) == long)
        for text in ["", "   ", "first\nsecond", "first\r\nsecond", long + "x"] {
            #expect(SearchTab.query(ofSelection: text) == "")
        }
    }
}
