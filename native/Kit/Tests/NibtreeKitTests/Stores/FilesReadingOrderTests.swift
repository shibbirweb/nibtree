import Testing

@testable import NibtreeKit

/// Two reads of one folder on their way at once: that of an operation, and the refresh that the watcher asks for.
@MainActor
@Suite("Files reading order", .timeLimit(.minutes(2)))
struct FilesReadingOrderTests {
    /// Waits until the operation reads its folder, lets a refresh begin after it, and answers only the first.
    private func answerFirst(_ panel: OpenFiles) async {
        #expect(await eventually { panel.player.held.count == 1 })
        Task { await panel.files.refresh() }
        #expect(await eventually { panel.player.held.count == 2 })
        panel.player.answer(panel.player.held[0])
    }

    @Test("a file that went to the Trash has no row once the operation ends, though a refresh is on its way")
    func trash() async throws {
        let panel = try await OpenFiles()
        defer { panel.player.stop() }
        panel.player.holdsAlso = ["list_directories"]
        async let trashed: Void = panel.files.run(.trash, on: panel.entries("/w/README.md"))
        await panel.answer("")
        await answerFirst(panel)
        await trashed
        #expect(!panel.rows.contains("/w/README.md"))
    }

    @Test("a copy has its row once the operation ends, though a refresh is on its way")
    func copy() async throws {
        let panel = try await OpenFiles()
        defer { panel.player.stop() }
        panel.player.holdsAlso = ["list_directories"]
        async let copied: Void = panel.files.run(.duplicate, on: panel.entries("/w/README.md"))
        await answerFirst(panel)
        await copied
        #expect(panel.rows.contains("/w/copy of README.md"))
        #expect(panel.files.selectedEntries.map(\.name) == ["copy of README.md"])
    }

    @Test("the older of two answers does not come back when it is the last, whichever way they end")
    func orders() async throws {
        let panel = try await OpenFiles()
        defer { panel.player.stop() }
        panel.player.holdsAlso = ["list_directories"]
        for (index, order) in [[0, 1, 2], [2, 1, 0], [1, 2, 0], [1, 0, 2]].enumerated() {
            panel.player.held = []
            for count in 1...3 {
                Task { await panel.files.refresh() }
                #expect(await eventually { panel.player.held.count == count })
            }
            let calls = panel.player.held
            for number in order {
                // Each answer is of its own time.
                panel.player.entries["/w"] = Samples.entries("\(index)-\(number).txt")
                panel.player.answer(calls[number])
                try await Task.sleep(for: .milliseconds(50))
                let newest = order.prefix { $0 != number }.reduce(number) { max($0, $1) }
                let expected = ["/w/\(index)-\(newest).txt"]
                #expect(await eventually { panel.rows == expected }, "\(order), after \(number)")
            }
            #expect(await eventually { !panel.files.isReading })
            // The oldest call may still be ending: the panel stops reading with the newest answer.
            #expect(await eventually { panel.files.answered.isEmpty })
        }
    }

    @Test("an operation ends when the panel hides, the workspace closes or a read fails under it")
    func ends() async throws {
        for way in ["hide", "close", "fail"] {
            let panel = try await OpenFiles()
            defer { panel.player.stop() }
            panel.player.holdsAlso = ["list_directories"]
            async let copied: Void = panel.files.run(.duplicate, on: panel.entries("/w/README.md"))
            #expect(await eventually { panel.player.held.count == 1 }, "\(way)")
            switch way {
            case "hide": panel.files.hide()
            case "close": panel.player.store.closeWorkspace()
            default: break
            }
            if way == "fail" {
                panel.player.core.fail(panel.player.held[0], #"{"kind":"io","message":"Gone"}"#)
            } else {
                panel.player.answer(panel.player.held[0])
            }
            await copied
            #expect(panel.files.working.isEmpty, "\(way)")
            #expect(panel.files.tree.children.isEmpty == (way != "fail"), "\(way)")
            #expect(panel.files.rootError == (way == "fail" ? "Gone" : nil), "\(way)")
        }
    }
}
