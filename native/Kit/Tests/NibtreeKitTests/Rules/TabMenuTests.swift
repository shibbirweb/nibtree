import Testing

@testable import NibtreeKit

/// A tab's menu, in the words of `editorTabMenu.ts`, and what the empty editor offers.
@MainActor
@Suite("Tab menu", .timeLimit(.minutes(1)))
struct TabMenuTests {
    /// "-" for a line between the items, and an item that is off in brackets.
    private func words(_ lines: [TabMenuLine]) -> [String] {
        lines.map { line in
            switch line {
            case .separator: "-"
            case .item(let item): item.isDisabled ? "(\(item.label))" : item.label
            }
        }
    }

    @Test("of a file")
    func file() async throws {
        let window = try await TabsPlayer()
        defer { window.stop() }
        window.openAll("a")
        window.tabs.openFile("/w/b.ts")
        let split = ["-", "Split Right", "Split Down", "Move to Right Group"]
        let file = [
            "-", "(Show Local History)", "-", "Copy Path", "Copy Relative Path", "-", "(Compare with Clipboard)",
            "(Compare with...)",
        ]
        #expect(
            words(window.tabs.menu(of: "/w/b.ts", in: 0)) == [
                "Keep Open", "Pin Tab", "-", "Close", "Close Others", "(Close to the Right)", "Close All",
            ] + split + file)
        window.tabs.setPinned("/w/a.ts", true)
        window.settings.set(Preferences.splitEditor, to: false)
        #expect(
            words(window.tabs.menu(of: "/w/a.ts", in: 0)) == [
                "Unpin Tab", "-", "Close", "Close Others", "Close to the Right", "Close All",
            ] + file)
        #expect(window.tabs.menu(of: "/w/gone.ts", in: 0) == [])
    }

    @Test("of the other kinds")
    func others() async throws {
        let window = try await TabsPlayer()
        defer { window.stop() }
        window.settings.set(Preferences.splitEditor, to: false)
        let ends: [(String, [String])] = [
            ("commit:abcd1234@/w", ["-", "Copy Commit Hash"]), ("git-reflog:%2Fw", []),
            ("git-fileHistory:%2Fw|a.ts", ["-", "Copy Relative Path"]), ("branches-changes:%2Fw", []),
        ]
        for (path, end) in ends {
            window.tabs.openOther(path)
            let lines = words(window.tabs.menu(of: path, in: 0))
            #expect(lines.drop { $0 != "Close All" && $0 != "(Close All)" }.dropFirst() == end[...], "\(path)")
        }
    }

    @Test("its items do what they say")
    func performs() async throws {
        let window = try await TabsPlayer()
        defer { window.stop() }
        var copied: [String] = []
        window.tabs.copyText = { text in
            copied.append(text)
            return copied.count == 1
        }
        window.openAll("a", "b", "c", "d")
        await window.tabs.perform(.copy("a.ts"), on: "/w/a.ts", in: 0)
        await window.tabs.perform(.copy("/w/a.ts"), on: "/w/a.ts", in: 0)
        #expect(copied == ["a.ts", "/w/a.ts"])
        #expect(window.player.notes.map(\.title) == ["Copied to clipboard", "Could not copy"])
        await window.tabs.perform(.closeRight, on: "/w/c.ts", in: 0)
        #expect(window.names == ["a", "b", "c"])
        await window.tabs.perform(.setPinned(true), on: "/w/b.ts", in: 0)
        await window.tabs.perform(.closeOthers, on: "/w/c.ts", in: 0)
        #expect(window.names == ["b^", "c"])
        await window.tabs.perform(.closeAll, on: "/w/c.ts", in: 0)
        #expect(window.names == ["b^"])
        await window.tabs.perform(.waiting(part: 57), on: "/w/b.ts", in: 0)
        await window.tabs.perform(.close, on: "/w/b.ts", in: 0)
        #expect(window.names == [])
        window.tabs.openFile("/w/a.ts")
        await window.tabs.perform(.keepOpen, on: "/w/a.ts", in: 0)
        #expect(window.names == ["a"])
    }

    @Test("its items for groups: the name of the other one, and what they do")
    func groups() async throws {
        let window = try await TabsPlayer()
        defer { window.stop() }
        let lines = { (path: String, groupId: Int) in
            words(TabMenu.groupLines(for: path, of: groupId, in: window.tabs.groups))
        }
        window.openAll("a", "b")
        await window.tabs.perform(.split(.down), on: "/w/a.ts", in: 0)
        #expect(window.strips == ["a b", "a"])
        #expect(window.tabs.groups.groups[0].active == "/w/b.ts")
        #expect(lines("/w/a.ts", 0) == ["Split Right", "Split Down", "Move to Bottom Group", "Close Group"])
        #expect(lines("/w/a.ts", 1)[2] == "Move to Top Group")
        #expect(lines("commit:abcd1234@/w", 0) == ["Move to Bottom Group", "Close Group"])
        await window.tabs.perform(.moveToOtherGroup, on: "/w/b.ts", in: 0)
        #expect(window.strips == ["a", "a b"])
        await window.tabs.perform(.split(.right), on: "/w/b.ts", in: 1)
        #expect(lines("/w/a.ts", 0)[2] == "Move to Next Group")
        await window.tabs.perform(.closeGroup, on: "/w/b.ts", in: 1)
        #expect(window.strips == ["a", "b"])
        for _ in 0..<9 {
            window.tabs.split("/w/b.ts", .down)
        }
        #expect(window.tabs.groups.groups.count == 8)
        #expect(lines("/w/a.ts", 0).prefix(2) == ["(Split Right)", "(Split Down)"])
    }

    @Test("an empty editor offers six things, with the keys someone gave them")
    func start() {
        let actions = StartAction.all([.viewLog: "CmdOrCtrl+Shift+Y", .editGoToFile: .removed])
        #expect(
            actions.map(\.label) == [
                "Review changes", "Show the Log", "Open a file from the Files panel", "Go to File",
                "Search Everywhere", "Navigation Bar",
            ])
        #expect(actions[0].keys == "Shift+Cmd+G")
        #expect(actions[1].keys == "Shift+Cmd+Y")
        #expect(actions[2].command == nil && actions[2].keys == nil)
        #expect(actions[3].keys == nil)
    }
}
