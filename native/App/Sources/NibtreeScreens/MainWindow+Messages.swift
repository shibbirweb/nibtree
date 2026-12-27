import AppKit
import NibtreeKit
import Observation

/// What the window asks and tells, and which repository it is about.
extension MainWindow {
    /// Opens a page of the project; a browser that does not open is told.
    func open(_ link: HelpLink) {
        if !link.open() {
            messages.show(.error, "Could not open the browser", detail: link.address)
        }
    }

    /// Select a Repository: Auto, or one that stays active whatever is on the screen
    /// (`openRepoPicker` in `src/lib/views/repoSelection.svelte.ts`).
    public func pickRepository() async {
        let question = PickQuestion(
            title: "Select a Repository", placeholder: "Type to filter repositories",
            items: RepoPicks.items(
                store.repositories, statuses: store.statuses, isAuto: settings.state.followsOpenTab,
                activeRoot: store.activeRepository?.root))
        guard let picked = await dialogs.pick(question) else {
            return
        }
        let isAuto = picked == RepoPicks.auto
        settings.update { $0.followsOpenTab = isAuto }
        if !isAuto {
            await store.setActiveRepository(root: picked)
        }
    }

    /// While Auto is on, the active repository follows what is on the screen (`followOpenTab`).
    func followScreen() {
        let screen = withObservationTracking {
            settings.state.followsOpenTab ? store.screenRepository(changes, shownTab: tabs.shown) : .active
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.followScreen()
            }
        }
        if let repoRoot = screenFollower.moved(to: screen), repoRoot != store.activeRepository?.root {
            Task { [store] in
                await store.setActiveRepository(root: repoRoot)
            }
        }
    }

    /// Tells a scene's message, for the pictures.
    public func show(_ note: SceneNote) {
        let time = note.minutesAgo.map { Date(timeIntervalSinceNow: -60 * Double($0) - SceneNote.margin) }
        messages.show(note.kind, note.title, detail: note.detail, source: note.source, time: time)
        for toast in messages.toasts.items {
            // As under the pointer: it stays while the picture is taken.
            messages.toasts.hold(toast.id, true)
        }
    }

    /// The words of what lies over the shell and of the notifications, to find a scene's `waitFor`.
    public var wordsOverShell: [String] {
        let isPanelShown = messages.notifications.isShown
        let entries = isPanelShown ? messages.notifications.list.entries.map(\.title) : []
        let welcome = store.folders.isEmpty
            ? WelcomeList.shownWords(settings.state, page: chrome.welcome.page, query: chrome.welcome.query) : []
        return welcome + entries + (isPanelShown && entries.isEmpty ? ["No notifications"] : [])
            + messages.toasts.items.map(\.title) + menuWords + popups.shownWords + bar.shownWords
            + [dialogs.active?.title].compactMap { $0 }
    }
}
