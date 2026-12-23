import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// PickList.svelte's rows and moves (logic/pickModel.ts), how long a move holds, and the list's sizes.
@Suite("PickList")
@MainActor
struct PickListTests {
    private let items = [
        NPickItem(value: "new", label: "Create new branch...", pinned: true),
        NPickItem(value: "main", label: "main", description: "current", group: "Local"),
        NPickItem(value: "dev", label: "develop", group: "Local"),
        NPickItem(value: "old", label: "old-work", group: "Local", disabled: true),
        NPickItem(value: "origin/main", label: "origin/main", group: "Remote"),
    ]

    private func names(_ rows: [NPickRow]) -> [String] {
        rows.map { row in
            switch row {
            case .group(let label): "# \(label)"
            case .item(let item): item.value
            }
        }
    }

    @Test("no filter lists everything under group headings; spaces are no filter")
    func everything() {
        let all = ["new", "# Local", "main", "dev", "old", "# Remote", "origin/main"]
        #expect(names(NPickModel.rows(items, query: "")) == all)
        #expect(names(NPickModel.rows(items, query: "  ")) == all)
        #expect(NPickModel.rows([], query: "").isEmpty)
    }

    @Test("a filter keeps items with every word, in label or description, and pinned items")
    func filter() {
        #expect(names(NPickModel.rows(items, query: "MAIN cur")) == ["new", "# Local", "main"])
        #expect(names(NPickModel.rows(items, query: "nope")) == ["new"])
    }

    @Test("moving skips headings and disabled items, and stops at the ends")
    func moving() {
        let rows = NPickModel.rows(items, query: "")
        #expect(NPickModel.step(rows, from: 0, direction: 1) == 2)
        #expect(NPickModel.step(rows, from: 3, direction: 1) == 6)
        #expect(NPickModel.step(rows, from: 6, direction: 1) == 6)
        #expect(NPickModel.step(rows, from: 2, direction: -1) == 0)
        #expect(NPickModel.step([], from: -1, direction: 1) == -1)
        #expect(NPickModel.step([], from: -1, direction: -1) == -1)
    }

    @Test("it starts on the first item, or the first unpinned match while filtering")
    func initial() {
        let start = { (query: String) in NPickModel.initial(NPickModel.rows(items, query: query), query: query) }
        #expect(start("") == 0)
        #expect(start("dev") == 2)
        #expect(start("nope") == 0)
        #expect(start("old") == 0)
        #expect(NPickModel.initial([], query: "x") == -1)
    }

    @Test("a move holds for its items and filter only")
    func holds() {
        let move = NPickMove(index: 2, query: "ma", items: items, pointer: nil)
        #expect(move.holds(items, query: "ma"))
        #expect(!move.holds(items, query: "mai"))
        #expect(!move.holds(Array(items.dropLast()), query: "ma"))
    }

    @Test("the list is at most its token height, and half of a short window")
    func most() {
        #expect(NPickListLook.cap(window: nil) == GMPickListTokens.maxHeight)
        #expect(NPickListLook.cap(window: 2000) == GMPickListTokens.maxHeight)
        #expect(NPickListLook.cap(window: 400) == 200)
    }

    @Test("a heading is in capitals")
    func heading() {
        #expect(NPickListLook.heading("Local").text == "LOCAL")
    }
}
