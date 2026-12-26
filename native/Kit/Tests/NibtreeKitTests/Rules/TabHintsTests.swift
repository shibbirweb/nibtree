import Testing

@testable import NibtreeKit

/// The cases of `tabHints.test.ts`, and the labels of `tabs.test.ts` and `terminalTabs.test.ts`.
@Suite("Tab hints")
struct TabHintsTests {
    @Test("the folder that tells them apart, going up as far as needed")
    func folders() {
        #expect(TabHints.folders(of: ["apps/web/index.ts", "apps/api/index.ts"]) == ["web", "api"])
        #expect(
            TabHints.folders(of: ["/w/shop/prices.ts", "/w/shop-fix-tax/prices.ts"]) == ["shop", "shop-fix-tax"])
        #expect(TabHints.folders(of: ["/a/x/i.ts", "/b/x/i.ts", "/c/y/i.ts"]) == ["a/x", "b/x", "y"])
        #expect(TabHints.folders(of: ["i.ts", "x/i.ts"]) == [nil, "x"])
        // One path is the end of the other.
        #expect(TabHints.folders(of: ["/x/i.ts", "/a/x/i.ts"]) == ["x", "a/x"])
    }

    @Test("only files with the same name get one")
    func labels() {
        let labels = TabLabel.labels(of: [
            "/w/shop/src/prices.ts", "/w/shop-fix-tax/src/prices.ts", "/w/shop/lib/prices.ts", "/w/README.md",
        ])
        #expect(labels.map(\.name) == ["prices.ts", "prices.ts", "prices.ts", "README.md"])
        #expect(labels.map(\.hint) == ["shop/src", "shop-fix-tax/src", "lib", nil])
    }

    @Test("another kind of tab never shares a name with a file")
    func otherKinds() {
        let labels = TabLabel.labels(of: [
            "terminal:1", "/w/Terminal", "untitled:abc1", "/w/Untitled", "commit:a9f492bf1c2d3e4f@/w",
        ])
        #expect(labels.map(\.name) == ["Terminal", "Terminal", "Untitled", "Untitled", "a9f492bf"])
        #expect(labels.allSatisfy { $0.hint == nil })
    }

    @Test("the tooltip is the path, and says how to keep a preview")
    func tooltips() {
        #expect(EditorTab(path: "/w/é.ts").tooltip == "/w/é.ts")
        #expect(
            EditorTab(path: "/w/é.ts", isPreview: true).tooltip == "/w/é.ts (preview: double-click to keep open)")
    }
}
