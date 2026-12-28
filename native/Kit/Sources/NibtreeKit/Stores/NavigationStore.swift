import Observation

/// Back and Forward of a window (`src/lib/stores/navigation.svelte.ts`). It notes where the caret comes to rest, and
/// goes back there. A step only shows a tab and moves its caret: it closes, saves and reads nothing by itself.
@MainActor
@Observable
public final class NavigationStore {
    public private(set) var canGoBack = false
    public private(set) var canGoForward = false

    /// A step on its way to its place.
    private struct Step {
        let claim: WindowKeyboard.Claim
        let end: ContinuousClock.Instant
        /// The tab and the group that show: those it began in, and once a file opens those of that one.
        var shown: PathKey?
        var groupId: Int
        /// The file that opens.
        var target: PathKey?
        /// It ended with the person in front of what they were typing for.
        var hasCome = true
    }

    @ObservationIgnored private var step: Step?
    /// The number of the step on its way, or of the last one.
    @ObservationIgnored public private(set) var stepTurn = 0
    /// What was typed during the last step belongs to where the person is now.
    @ObservationIgnored public private(set) var hasCome = true
    /// How long a step may take. After that it changes nothing any more.
    @ObservationIgnored var limit = FilesInEditor.showLimit
    /// Shows a file in Changes, and in part 35 a commit in the Log.
    @ObservationIgnored var showOther: @MainActor (NavPlace) async -> NavHistory.Outcome = { _ in .gone }
    @ObservationIgnored let history = NavHistory()
    /// The step under way found a place that is gone.
    @ObservationIgnored private var hasSkipped = false
    @ObservationIgnored private var knownSession = 0
    private let texts: FilesInEditor

    private var tabs: TabsStore { texts.tabs }

    public var isTraveling: Bool { step != nil }

    /// Whoever asked for the step is in another tab, another group or another view by now.
    public var isLeft: Bool {
        guard let step else {
            return false
        }
        guard tabs.shown.map({ PathKey($0) }) == step.shown, tabs.groups.focused.id == step.groupId else {
            return true
        }
        let isThere = step.target.map { texts.editor(of: $0.path)?.hasKeyboard == true } ?? false
        return !isThere && !texts.keyboard.allows(step.claim)
    }

    public init(texts: FilesInEditor) {
        self.texts = texts
        texts.host.places = EditorHost.Places(
            isAt: { [weak self] in self?.note($0, isMoved: $1) },
            gone: { [weak self] in self?.forget($0) },
            followed: { [weak self] moves in self?.history.follow { moves.moved($0) } })
        followFolders()
    }

    // MARK: Noting

    /// Notes a place that is no file, such as a commit that opened.
    public func record(_ place: NavPlace) {
        history.record(place)
        tell()
    }

    /// The caret of the file on the screen is at a line. With `isMoved` no person moved it.
    private func note(_ file: NavPlace.File, isMoved: Bool) {
        let isCarried = (isTraveling || isMoved) && history.carry(to: file)
        if !isCarried, !isTraveling {
            history.record(.file(file))
        }
        tell()
    }

    private func forget(_ filePath: String) {
        history.forget(PathKey(filePath))
        tell()
    }

    private func tell() {
        let (back, forward) = (!history.back.isEmpty, !history.forward.isEmpty)
        if back != canGoBack {
            canGoBack = back
        }
        if forward != canGoForward {
            canGoForward = forward
        }
    }

    /// The places of another workspace are of no use here. A folder that is added to this one or taken out changes
    /// nothing: the files of one that is not there count as gone.
    private func followFolders() {
        withObservationTracking {
            _ = texts.workspace.folders
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.followFolders()
            }
        }
        let session = texts.workspace.session
        if session != knownSession {
            knownSession = session
            history.clear()
            // The first tab of the new one may show already.
            texts.tellPlace()
            tell()
        }
    }

    // MARK: Going

    public func goBack() async {
        await start(.navGoBack)?.value
    }

    public func goForward() async {
        await start(.navGoForward)?.value
    }

    /// One step, by its command. It is on its way at once: a key that comes next is for the file it goes to. One at a
    /// time, as two that overlap would undo each other: nil then.
    @discardableResult
    public func start(_ command: CommandId) -> Task<Void, Never>? {
        guard !isTraveling else {
            return nil
        }
        hasSkipped = false
        stepTurn += 1
        step = Step(
            claim: texts.keyboard.claim(), end: ContinuousClock.now + limit,
            shown: tabs.shown.map { PathKey($0) }, groupId: tabs.groups.focused.id)
        return Task {
            await travel(command == .navGoForward ? .forward : .back)
        }
    }

    private func travel(_ direction: NavHistory.Direction) async {
        let shown = await history.travel(direction) { place in
            let outcome = await self.go(to: place)
            self.hasSkipped = self.hasSkipped || outcome == .gone
            return outcome
        }
        hasCome = step?.hasCome ?? false
        step = nil
        if shown == nil {
            // Whoever went elsewhere meanwhile is there now.
            texts.tellPlace()
        }
        tell()
        if shown == nil, hasSkipped {
            texts.workspace.tell(
                WorkspaceNote(
                    .info, direction == .back ? "Nothing left to go back to" : "Nothing left to go forward to",
                    detail: "Those places no longer exist."))
        }
    }

    private func go(to place: NavPlace) async -> NavHistory.Outcome {
        guard case .file(let file) = place else {
            // Nothing there takes what was typed on the way: a Delete would ask to discard the change it came to.
            step?.hasCome = false
            return await showOther(place)
        }
        let isOpen = tabs.all.contains { $0.key == file.path }
        if !isOpen {
            switch await isGone(file.path.path) {
            case true?: return .gone
            case false?: break
            case nil:
                step?.hasCome = false
                return .cancelled
            }
        }
        // Whatever opens takes the place of the preview tab, which would close: it stays from now on.
        let group = tabs.groups.focused
        if !isOpen, let preview = group.tabs.first(where: { $0.isPreview }) {
            tabs.keep(preview.path, in: group.id)
        }
        step?.target = file.path
        step?.shown = file.path
        step?.groupId = tabs.groups.target(of: file.path.path)
        do {
            try await texts.show(
                file.path.path, at: TextPlace(line: file.line + 1), pin: false,
                within: step.map { $0.end - .now } ?? .zero)
            return .shown
        } catch FilesInEditor.ShowProblem.isElsewhere {
            step?.hasCome = false
            return .cancelled
        } catch {
            // Its tab shows, and says why there is no text.
            step?.hasCome = false
            return .shown
        }
    }

    /// Nil when the disk did not answer in time, or the person went elsewhere meanwhile.
    private func isGone(_ filePath: String) async -> Bool? {
        let asking = OpenEnded { [tabs] in await tabs.isGone(filePath) }
        while asking.value == nil, !isLeft, let step, ContinuousClock.now < step.end {
            try? await Task.sleep(for: .milliseconds(5))
        }
        return isLeft ? nil : asking.value
    }
}
