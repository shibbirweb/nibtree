import AppKit
import NibtreeKit
import NibtreeUI
import Testing

@testable import NibtreeScreens

/// Toasts, the Notifications panel, the questions and the status bar of real windows.
@MainActor
@Suite("Window messages", .serialized, .timeLimit(.minutes(1)))
struct WindowMessagesTests {
    @MainActor
    private final class Heard {
        var runs = 0
        var links: [String] = []
    }

    private func openWindow() async throws -> MainWindow {
        let repo = #"{"root":"/x/é","name":"é","relativePath":"","submodule":false,"worktree":false}"#
        let core = AnsweringCore(["open_workspace": #"{"root":"/x/é","name":"é","repos":["# + repo + "]}"])
        let client = CoreClient(transport: core)
        try client.start()
        let window = MainWindow(
            named: "Messages", client: client, windowLabel: "messages \(UUID().uuidString)", isPicture: true)
        await window.store.open(folderPath: "/x/é")
        // This core answers no status: what the store told about it is not what these tests are about.
        window.messages.notifications.clear()
        for toast in window.messages.toasts.items {
            window.messages.toasts.dismiss(toast.id)
        }
        return window
    }

    private func wait(until isDone: () -> Bool) async throws {
        for _ in 0..<300 where !isDone() {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(isDone())
    }

    // MARK: Messages

    @Test("what the store tells is a toast and an entry; an error of 200 lines too, and the window draws it")
    func tells() async throws {
        let window = try await openWindow()
        defer { window.close() }
        let long = (1...200).map { "hint: line \($0)" }.joined(separator: "\n")
        window.store.onNote(WorkspaceNote(.error, "Could not push main", detail: long, source: "é"))
        let messages = window.messages
        #expect(messages.toasts.items.map(\.title) == ["Could not push main"])
        #expect(messages.toasts.items.first?.source == "é")
        #expect(messages.notifications.list.entries.map(\.detail) == [long])
        _ = try WindowPicture.draw(window)
        window.commands.run(.viewNotifications)
        try await Task.sleep(for: .milliseconds(100))
        _ = try WindowPicture.draw(window)
    }

    @Test("of 20 at once four show, the newest, and the list has them all")
    func many() async throws {
        let window = try await openWindow()
        defer { window.close() }
        for number in 1...20 {
            window.messages.show(.info, "Fetched \(number)")
        }
        #expect(window.messages.toasts.items.map(\.title) == (17...20).map { "Fetched \($0)" })
        #expect(window.messages.notifications.list.entries.count == 20)
    }

    @Test("a link runs once, from the toast or from the list, and then goes from both")
    func links() async throws {
        let window = try await openWindow()
        defer { window.close() }
        let (messages, heard) = (window.messages, Heard())
        let undo = NotificationAction(label: "Undo") { heard.runs += 1 }
        let first = messages.show(.success, "Discarded 3 lines", action: undo)
        let toast = try #require(messages.toasts.items.first)
        messages.toasts.runAction(toast.id)
        messages.runAction(first)
        #expect(heard.runs == 1)
        let second = messages.show(.success, "Stashed", action: undo)
        messages.runAction(second)
        #expect(heard.runs == 2)
        #expect(messages.toasts.items.isEmpty)
        let offered = messages.notifications.list.entries.filter { messages.notifications.offersAction($0) }
        #expect(offered.isEmpty)
    }

    @Test("Do Not Disturb lets only errors pop up, and the menu checks it")
    func quiet() async throws {
        let window = try await openWindow()
        defer { window.close() }
        window.commands.run(.viewDoNotDisturb)
        #expect(MenuState(window.menuInputs)[.viewDoNotDisturb]?.isChecked == true)
        window.messages.show(.warning, "Behind")
        window.messages.show(.error, "Failed")
        #expect(window.messages.toasts.items.map(\.title) == ["Failed"])
        #expect(window.messages.notifications.list.unreadAlerts == 2)
        window.commands.run(.viewDoNotDisturb)
        window.messages.show(.info, "Fetched")
        #expect(window.messages.toasts.items.count == 2)
    }

    @Test("while the panel is shown, however it opened, all is read and nothing pops up")
    func panel() async throws {
        let window = try await openWindow()
        defer { window.close() }
        let notifications = window.messages.notifications
        window.messages.show(.error, "Before")
        window.commands.run(.viewNotifications)
        try await wait { notifications.isShown }
        #expect(notifications.list.unreadAlerts == 0)
        #expect(notifications.fresh.count == 1)
        window.messages.show(.error, "While it is shown")
        #expect(window.messages.toasts.items.map(\.title) == ["Before"])
        // At once, before the window has followed.
        window.settings.update { $0.hidePanel(.notifications) }
        window.messages.show(.error, "After")
        #expect(window.messages.toasts.items.map(\.title) == ["Before", "After"])
        // Without a folder there is no panel, whatever the state says.
        window.settings.update { $0.showPanel(.notifications) }
        window.store.closeWorkspace()
        window.messages.show(.error, "Could not open gone")
        #expect(window.messages.toasts.items.last?.title == "Could not open gone")
    }

    // MARK: Links

    @Test("the star, the menu of the bug button and the Help menu open their pages; a browser that does not is told")
    func pages() async throws {
        let window = try await openWindow()
        let (heard, usual) = (Heard(), HelpLink.show)
        defer {
            HelpLink.show = usual
            window.close()
        }
        HelpLink.show = { url in
            heard.links.append(url.absoluteString)
            return true
        }
        for item in MainStatusBar.feedbackItems({ window.open($0) }) {
            guard case .command(let command) = item else {
                Issue.record("Not a command")
                continue
            }
            command.action()
        }
        window.commands.run(.helpStar)
        #expect(heard.links.count == 3)
        #expect(heard.links[0].contains("template=bug_report.yml&labels=bug&version=0.0.0&platform=macOS%20"))
        #expect(heard.links[1].contains("template=feature_request.yml"))
        #expect(heard.links[2] == "https://github.com/shibbirweb/nibtree")
        #expect(HelpLink.allCases.allSatisfy { URL(string: $0.address) != nil })
        HelpLink.show = { _ in false }
        window.commands.run(.helpDocs)
        #expect(window.messages.toasts.items.last?.title == "Could not open the browser")
    }

    // MARK: Questions

    @Test("a question draws, rests the menu, and a window that closes answers it with no")
    func question() async throws {
        let window = try await openWindow()
        let long = String(repeating: "a very long name ", count: 60)
        let asking = Task {
            await window.dialogs.confirm(
                ConfirmQuestion(title: "Discard?", message: long, confirmLabel: "Discard", isDanger: true))
        }
        try await wait { window.dialogs.active != nil }
        #expect(window.isDialogOpen)
        _ = try WindowPicture.draw(window)
        window.close()
        #expect(await asking.value == false)
        #expect(!window.isDialogOpen)
    }

    @Test("the repository picker turns Auto off with a repository and on again")
    func picker() async throws {
        let window = try await openWindow()
        defer { window.close() }
        #expect(window.settings.state.followsOpenTab)
        for (value, isAuto) in [("/x/é", false), (RepoPicks.auto, true)] {
            let picking = Task { await window.pickRepository() }
            try await wait { window.dialogs.active != nil }
            let question = try #require(window.dialogs.active)
            #expect(question.title == "Select a Repository")
            window.dialogs.answer(question.id, with: .value(value))
            await picking.value
            #expect(window.settings.state.followsOpenTab == isAuto)
        }
        let cancelling = Task { await window.pickRepository() }
        try await wait { window.dialogs.active != nil }
        window.dialogs.answer(try #require(window.dialogs.active).id, with: nil)
        await cancelling.value
        #expect(window.settings.state.followsOpenTab)
    }
}
