import AppKit
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// logic/findBar.ts: the counter's words and the bar's own keys.
@Suite("FindBar logic")
struct FindBarLogicTests {
    @Test("the counter is empty without a query, and counts matches or says none")
    func counter() {
        #expect(NFindBarLogic.counter(query: "", current: 0, total: 0).isEmpty)
        #expect(NFindBarLogic.counter(query: "total", current: 2, total: 5) == "2 of 5")
        #expect(NFindBarLogic.counter(query: "total", current: 0, total: 0) == "No results")
    }

    @Test("Return steps, Escape closes; other keys and composed text are not the bar's")
    func keys() {
        #expect(NFindBarLogic.action(.enter, shift: false, composing: false) == .next)
        #expect(NFindBarLogic.action(.enter, shift: true, composing: false) == .previous)
        #expect(NFindBarLogic.action(.escape, shift: false, composing: false) == .close)
        #expect(NFindBarLogic.action(.down, shift: false, composing: false) == nil)
        #expect(NFindBarLogic.action(nil, shift: false, composing: false) == nil)
        #expect(NFindBarLogic.action(.enter, shift: false, composing: true) == nil)
    }
}

/// The grid and the words of FindBar.svelte.
@Suite("FindBar look")
@MainActor
struct FindBarLookTests {
    private func look(
        query: String = "total", counter: String = "2 of 5", problem: String? = nil, editable: Bool = true,
        replaceOpen: Bool = false, active: Bool = true, titles: NFindBarTitles = .init()
    ) -> NFindBarLook {
        NFindBarLook(
            query: query, replacement: "sum", counter: counter, problem: problem, editable: editable,
            replaceOpen: replaceOpen, active: active, selectAll: true, exclude: true, titles: titles)
    }

    private func parts(_ look: NFindBarLook, width: CGFloat) -> [NFindBarPart] {
        look.geometry(width: width).buttons.map(\.part)
    }

    @Test("one row, or two with Replace open, over the bottom border")
    func height() {
        #expect(look().height == 31)
        #expect(look(replaceOpen: true).height == 58)
    }

    @Test("the field grows to its most, and close stays at the end")
    func wide() {
        let geometry = look().geometry(width: 900)
        #expect(geometry.find == CGRect(x: 34, y: 3, width: 360, height: 24))
        #expect(geometry.buttons.last?.box == CGRect(x: 870, y: 3, width: 24, height: 24))
        #expect(geometry.togglesLeft + NFindBarLook.togglesWidth == 391)
    }

    @Test("a bar for a read-only editor has no chevron but keeps its gap")
    func readOnly() {
        #expect(look(editable: false).geometry(width: 900).find.minX == 10)
        #expect(parts(look(editable: false), width: 900) == [.previous, .next, .selectAll, .close])
    }

    @Test("a narrow bar drops Select All and Exclude, a tiny one the counter too")
    func narrow() {
        let open = look(replaceOpen: true)
        #expect(
            parts(open, width: 481) == [
                .showReplace, .previous, .next, .selectAll, .close, .replace, .replaceAll, .exclude,
            ])
        #expect(parts(open, width: 480) == [.showReplace, .previous, .next, .close, .replace, .replaceAll])
        #expect(open.geometry(width: 301).counterLeft != nil)
        #expect(open.geometry(width: 300).counterLeft == nil)
    }

    @Test("the counter keeps its least width until the bar shrinks")
    func counter() {
        let empty = look(counter: "")
        // The field takes what is left: the bar less its paddings, gaps, chevron, close, two buttons and the counter.
        #expect(empty.geometry(width: 381).find.width == 199)
        #expect(empty.geometry(width: 380).find.width == 246)
    }

    @Test("the pointer finds buttons and fields, and leaves the toggles alone")
    func pointer() throws {
        let look = look(replaceOpen: true)
        let geometry = look.geometry(width: 640)
        #expect(look.part(at: CGPoint(x: 10, y: 10)) == .showReplace)
        #expect(look.part(at: CGPoint(x: 60, y: 10)) == .field(.find))
        #expect(look.part(at: CGPoint(x: geometry.togglesLeft + 5, y: 10)) == nil)
        #expect(look.part(at: CGPoint(x: 60, y: 40)) == .field(.replace))
        let all = try #require(geometry.buttons.first { $0.part == .replaceAll })
        #expect(look.part(at: CGPoint(x: all.box.midX, y: all.box.midY)) == .replaceAll)
    }

    @Test("tooltips: the caller's, else the plain name; a field shows its problem")
    func titles() {
        let titles = NFindBarTitles(next: "Next (F3)", showReplace: "Replace (Cmd+R)")
        #expect(look(titles: titles).title(.next) == "Next (F3)")
        #expect(look(titles: titles).title(.previous) == "Previous Occurrence")
        #expect(look(titles: titles).title(.showReplace) == "Replace (Cmd+R)")
        #expect(look(replaceOpen: true, titles: titles).title(.showReplace) == "Hide Replace Field")
        #expect(look().title(.field(.find)) == nil)
        #expect(look(problem: "Bad regex").title(.field(.find)) == "Bad regex")
    }

    @Test("without matches only the chevron, the fields and close can be used")
    func disabled() {
        let look = look(active: false)
        #expect(look.isEnabled(.showReplace) && look.isEnabled(.close) && look.isEnabled(.field(.find)))
        #expect(!look.isEnabled(.next) && !look.isEnabled(.replaceAll) && !look.isEnabled(.exclude))
    }
}

/// What a find bar hears, and its `focus()`. The window is the test's own and never on screen.
extension Windowed {
    @Suite("FindBar keys")
    @MainActor
    struct FindBarWatchTests {
        private func key(_ code: UInt16, in window: NSWindow) throws -> NSEvent {
            try #require(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, characters: "",
                    charactersIgnoringModifiers: "", isARepeat: false, keyCode: code))
        }

        @Test("a used key stops there, but not under a menu, nor once the field lost the keyboard")
        func keys() throws {
            let window = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            let dialog = NFindBarWatch()
            NOpenLayers.open(dialog, in: window)
            defer { NOpenLayers.close(dialog) }
            let watch = NFindBarWatch()
            watch.onKey = { event, field in field == .find && NCrumbKey(event) == .enter }
            watch.start(.find, in: window)
            defer { watch.stop() }
            let (enter, letter) = (try key(36, in: window), try key(0, in: window))
            #expect(!watch.passes(enter))
            #expect(watch.passes(letter))
            let menu = NFindBarWatch()
            NOpenLayers.open(menu, in: window)
            #expect(watch.passes(enter))
            NOpenLayers.close(menu)
            #expect(!watch.passes(enter))
            watch.stop(.replace)
            #expect(!watch.passes(enter))
            watch.stop(.find)
            #expect(watch.passes(enter))
        }

        @Test("a focus asked for before the bar shows waits for it, once")
        func control() {
            let control = NFindBarControl()
            control.focus(.replace, select: true)
            var asked: [NFindField] = []
            control.attach { field, _ in asked.append(field) }
            #expect(asked == [.replace])
            control.detach()
            control.attach { field, _ in asked.append(field) }
            control.focus(.find, select: false)
            #expect(asked == [.replace, .find])
        }
    }
}
