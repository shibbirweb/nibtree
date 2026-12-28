import Testing

@testable import NibtreeKit

/// The cases of `src/lib/stores/navHistory.test.ts`.
@Suite("Back and Forward")
@MainActor
struct NavHistoryTests {
    private func file(_ path: String, _ line: Int = 0) -> NavPlace { .file(NavPlace.File(path, line: line)) }

    private func commit(_ id: String, _ filePath: String? = nil, _ line: Int? = nil) -> NavPlace {
        .commit(NavPlace.Commit(repoRoot: "/repo", commitId: id, filePath: filePath, line: line))
    }

    private func change(_ line: Int, _ area: ChangeArea = .unstaged) -> NavPlace {
        .change(NavPlace.Change(repoRoot: "/repo", path: "a.ts", area: area, line: line))
    }

    private func history(_ places: NavPlace...) -> NavHistory {
        let history = NavHistory()
        for place in places {
            history.record(place)
        }
        return history
    }

    @Test("a terminal, a commit's tab and a text without a file are no places")
    func otherTabs() {
        let history = history(file("/work/a.ts"))
        #expect(!history.record(file("terminal:3")))
        #expect(!history.record(file("commit:a9f492bf@/work")))
        #expect(!history.record(file(UntitledTab.newPath())))
        #expect(history.current == file("/work/a.ts"))
        #expect(history.back.isEmpty)
    }

    @Test("small moves stay one place, jumps and other files are new ones")
    func moves() {
        let history = NavHistory()
        #expect(history.record(file("/a.ts")))
        #expect(!history.record(file("/a.ts", 9)))
        #expect(history.record(file("/a.ts", 19)))
        #expect(history.back == [file("/a.ts", 9)])
        #expect(history.record(file("/b.ts", 19)))
        // Two spellings of an accent are two files.
        #expect(history.record(file("/\u{E9}.ts")))
        #expect(history.record(file("/e\u{301}.ts")))
    }

    @Test("goes back and forward across files, and a jump forgets what was ahead")
    func steps() {
        let history = history(file("/a.ts"), file("/a.ts", 200), file("/b.ts"))
        #expect(history.goBack() == file("/a.ts", 200))
        #expect(history.goBack() == file("/a.ts"))
        #expect(history.goBack() == nil)
        #expect(history.goForward() == file("/a.ts", 200))
        #expect(history.goForward() == file("/b.ts"))
        #expect(history.goForward() == nil)
        _ = history.goBack()
        history.record(file("/c.ts"))
        #expect(history.forward.isEmpty)
        #expect(history.goBack() == file("/a.ts", 200))
    }

    @Test("keeps 50 places, and forgets the ones of a file")
    func limits() {
        let history = NavHistory()
        for index in 0...NavHistory.mostPlaces + 5 {
            history.record(file("/f\(index).ts"))
        }
        #expect(history.back.count == NavHistory.mostPlaces)
        history.forget(PathKey("/f10.ts"))
        #expect(!history.back.contains(file("/f10.ts")))
        #expect(history.back.count == NavHistory.mostPlaces - 1)
        history.forget(PathKey("/f55.ts"))
        #expect(history.current == nil)
    }

    @Test("a commit is one place, whatever file of it is named later")
    func commits() {
        let history = history(file("/a.ts", 120), commit("abc", "a.ts"))
        #expect(history.goBack() == file("/a.ts", 120))
        #expect(history.goForward() == commit("abc", "a.ts"))
        #expect(!history.record(commit("abc")))
        #expect(history.current == commit("abc", "a.ts"))
        #expect(history.record(commit("def")))
        #expect(!history.record(commit("def", "a.ts", 8)))
        #expect(history.current == commit("def", "a.ts", 8))
        #expect(history.record(commit("def", "b.ts")))
        history.forget(PathKey("a.ts"))
        #expect(history.back.count == 3)
    }

    @Test("nearby lines of a diff are one place, the other list another")
    func changes() {
        let history = history(change(0))
        #expect(!history.record(change(4)))
        #expect(history.record(change(4, .staged)))
        history.record(commit("abc", "a.ts", 30))
        #expect(history.goBack() == change(4, .staged))
        #expect(history.goBack() == change(4))
    }

    @Test("a line that moved by itself is no new place, and a renamed file keeps its places")
    func carrying() {
        let history = history(file("/w/a.ts", 500), file("/b.ts"))
        history.carry(to: NavPlace.File("/w/a.ts", line: 3))
        #expect(history.current == file("/b.ts"))
        _ = history.goBack()
        history.carry(to: NavPlace.File("/w/a.ts", line: 90))
        #expect(history.current == file("/w/a.ts", 90))
        #expect(history.back.isEmpty && history.forward == [file("/b.ts")])
        history.follow { $0 == "/w/a.ts" ? "/v/c.ts" : nil }
        #expect(history.current == file("/v/c.ts", 90))
        #expect(history.forward == [file("/b.ts")])
    }

    // MARK: A step that shows its place

    private func filled() -> NavHistory {
        history(file("/a.ts"), file("/gone.ts"), file("/b.ts"), file("/gone.ts", 300), file("/c.ts"))
    }

    @Test("a step ends where it went")
    func shown() async {
        let history = filled()
        #expect(await history.travel(.back) { _ in .shown } == file("/gone.ts", 300))
        #expect(await history.travel(.forward) { _ in .shown } == file("/c.ts"))
        #expect(await history.travel(.forward) { _ in .shown } == nil)
    }

    @Test("a place that is gone goes with all others of its file, and the next one is tried")
    func gone() async {
        let history = filled()
        let target = await history.travel(.back) { [gone = PathKey("/gone.ts")] in $0.isIn(gone) ? .gone : .shown }
        #expect(target == file("/b.ts"))
        #expect(history.back == [file("/a.ts")])
        #expect(history.forward == [file("/c.ts")])
        #expect(await history.travel(.back) { _ in .gone } == nil)
        #expect(history.back.isEmpty && history.current == file("/b.ts"))
    }

    @Test("a change that is gone leaves the other places of its file")
    func goneChange() async {
        let history = history(file("/repo/a.ts"), change(0), file("/repo/b.ts"))
        let target = await history.travel(.back) { place in
            if case .change = place { .gone } else { .shown }
        }
        #expect(target == file("/repo/a.ts"))
        #expect(history.goForward() == file("/repo/b.ts"))
        #expect(history.back == [file("/repo/a.ts")])
    }

    @Test("after a cancelled step everything is as before")
    func cancelled() async {
        let history = filled()
        let back = history.back
        #expect(await history.travel(.back) { _ in .cancelled } == nil)
        #expect(history.back == back && history.forward.isEmpty)
        #expect(history.current == file("/c.ts"))
    }

    @Test("what is forgotten during a step does not come back with it")
    func cleared() async {
        let history = filled()
        let target = await history.travel(.back) { _ in
            history.clear()
            return .gone
        }
        #expect(target == nil)
        #expect(history.back.isEmpty && history.current == nil)
    }
}
