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
}
