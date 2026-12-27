import AppKit
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// logic/crumbs.ts's places and keys, and the sizes and rows of CrumbPopup.svelte.
@Suite("CrumbPopup")
@MainActor
struct CrumbPopupTests {
    private let room = CGSize(width: 1200, height: 800)

    private func look(_ count: Int, message: String = "", note: String = "") -> NCrumbPopupLook {
        let entries = (0..<count).map { NCrumbEntry(id: "\($0)", name: "file\($0).ts", icon: .file) }
        return NCrumbPopupLook(entries: entries, placeholder: "Filter", message: message, error: false, note: note)
    }

    @Test("it opens under the crumb, its text in line with the crumb's")
    func below() {
        let place = NCrumbPlace(crumb: CGRect(x: 100, y: 40, width: 60, height: 20), room: room)
        #expect(place.left == 96)
        #expect(!place.above)
        #expect(place.top(height: 100) == 63)
        #expect(place.width == 340)
        #expect(place.maxHeight == 440)
    }

    @Test("it opens above the crumb when the room below is short")
    func above() {
        let place = NCrumbPlace(crumb: CGRect(x: 100, y: 700, width: 60, height: 20), room: room)
        #expect(place.above)
        #expect(place.top(height: 100) == 597)
        #expect(place.maxHeight == 440)
    }

    @Test("it stays inside a narrow room, and keeps its least height in a short one")
    func inside() {
        let right = NCrumbPlace(crumb: CGRect(x: 1150, y: 40, width: 40, height: 20), room: room)
        #expect(right.left == 852)
        let small = NCrumbPlace(
            crumb: CGRect(x: 0, y: 10, width: 40, height: 20), room: CGSize(width: 300, height: 100))
        #expect(small.left == 8)
        #expect(small.width == 284)
        #expect(!small.above)
        #expect(small.maxHeight == 120)
    }

    @Test("single steps wrap around, page steps stop at the ends")
    func moves() {
        #expect(NCrumbKey.down.action(selected: 2, count: 3, query: "") == .select(0))
        #expect(NCrumbKey.up.action(selected: 0, count: 3, query: "") == .select(2))
        #expect(NCrumbKey.pageDown.action(selected: 0, count: 3, query: "") == .select(2))
        #expect(NCrumbKey.pageUp.action(selected: 12, count: 30, query: "") == .select(2))
        #expect(NCrumbKey.down.action(selected: 0, count: 0, query: "") == .select(-1))
        #expect(NCrumbKey.down.action(selected: -1, count: 3, query: "") == .select(1))
    }

    @Test("Home and End move only while nothing is typed; Return needs an entry")
    func otherKeys() {
        #expect(NCrumbKey.home.action(selected: 2, count: 3, query: "") == .select(0))
        #expect(NCrumbKey.end.action(selected: 0, count: 3, query: "") == .select(2))
        #expect(NCrumbKey.end.action(selected: 0, count: 3, query: "a") == nil)
        #expect(NCrumbKey.enter.action(selected: 0, count: 3, query: "a") == .pick)
        #expect(NCrumbKey.enter.action(selected: -1, count: 0, query: "a") == nil)
        #expect(NCrumbKey.escape.action(selected: 0, count: 0, query: "") == .close)
        #expect(NCrumbKey.tab.action(selected: 0, count: 0, query: "") == .keep)
    }

    @Test("it is as high as its rows, and scrolls past the most it may take")
    func height() {
        let chrome = 2 + GMCrumbPopupTokens.fieldHeight + 2 * GMCrumbPopupTokens.listPadding
        #expect(look(3).height(most: nil) == chrome + 3 * GMCrumbPopupTokens.rowHeight)
        #expect(!look(3).scrolls(most: 440))
        #expect(look(60).scrolls(most: 440))
        #expect(!look(60).scrolls(most: nil))
        #expect(look(60).height(most: 440) == 442)
    }

    @Test("the message shows only without entries, the note always")
    func words() {
        #expect(look(0, message: "No matches").words.map(\.text) == ["No matches"])
        #expect(look(2, message: "No matches", note: "First 2").words.map(\.text) == ["First 2"])
        #expect(look(0).words.isEmpty)
    }

    @Test("a point finds its row, and none on the field, the padding or the note")
    func rows() {
        let popup = look(2, note: "First 2")
        popup.placed.width = 200
        let top = NCrumbPopupLook.listTop + GMCrumbPopupTokens.listPadding
        #expect(popup.row(at: CGPoint(x: 50, y: top - 1)) == nil)
        #expect(popup.row(at: CGPoint(x: 50, y: top + 1)) == 0)
        #expect(popup.row(at: CGPoint(x: 50, y: top + 25)) == 1)
        #expect(popup.row(at: CGPoint(x: 50, y: top + 49)) == nil)
        #expect(popup.row(at: CGPoint(x: 1, y: top + 1)) == nil)
    }

    @Test("a folder's chevron takes its room from the name")
    func names() {
        let file = NCrumbPopupLook.name(width: 200, folder: false)
        let folder = NCrumbPopupLook.name(width: 200, folder: true)
        #expect(file.x == 28)
        #expect(file.width == 166)
        #expect(file.width - folder.width == GMCrumbPopupTokens.gap + NIconSize.small.points)
    }

    @Test("the git state colors the name, and an ignored entry's icon too")
    func tones() {
        let entry = { (tone: NCrumbEntry.Tone?) in NCrumbEntry(id: "a", name: "a", icon: .file, tone: tone) }
        #expect(entry(.modified).nameTone == .accent)
        #expect(entry(.deleted).nameTone == .danger)
        #expect(entry(.search).nameTone == .textDim)
        #expect(entry(nil).nameTone == .text)
        #expect(entry(.ignored).iconTone == .textFaint)
        #expect(entry(.search).iconTone == .textDim)
    }
}

extension Windowed {
    /// What an open popup hears. The window is the test's own and never on screen.
    @Suite("CrumbPopup keys")
    @MainActor
    struct CrumbPopupWatchTests {
        @MainActor
        private final class Heard {
            var keys: [NCrumbKey?] = []
            var left = 0
        }

        private func makeWindow() -> NSWindow {
            let window = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            return window
        }

        /// A watch that uses the keys the list knows.
        private func makeWatch(in window: NSWindow) -> (watch: NCrumbPopupWatch, heard: Heard) {
            let (watch, heard) = (NCrumbPopupWatch(), Heard())
            watch.start(in: window)
            watch.typing = true
            watch.onKey = { event in
                let key = NCrumbKey(event)
                heard.keys.append(key)
                return key != nil
            }
            watch.onLeave = { heard.left += 1 }
            return (watch, heard)
        }

        private func key(
            _ code: UInt16, _ characters: String = "", _ flags: NSEvent.ModifierFlags = [], in window: NSWindow
        ) throws -> NSEvent {
            try #require(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, characters: characters,
                    charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code))
        }

        private func press(_ x: CGFloat, _ y: CGFloat, in window: NSWindow) throws -> NSEvent {
            try #require(
                NSEvent.mouseEvent(
                    with: .leftMouseDown, location: CGPoint(x: x, y: 200 - y), modifierFlags: [], timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        }

        @Test("the list's keys stop there, typing goes on to the field")
        func keys() throws {
            let window = makeWindow()
            let (watch, heard) = makeWatch(in: window)
            defer { watch.stop() }
            let events = [
                try key(125, in: window), try key(45, "n", .control, in: window), try key(45, "n", in: window),
                try key(115, "", .shift, in: window), try key(48, "\t", in: window),
            ]
            #expect(events.map { watch.passes($0) } == [false, false, true, true, false])
            #expect(heard.keys == [.down, .down, nil, nil, .tab])
        }

        @Test("while the field is on its way keys wait, Escape closes, and late ones are dropped")
        func waiting() throws {
            let window = makeWindow()
            let (watch, heard) = makeWatch(in: window)
            watch.start(in: window, waits: true)
            defer { watch.stop() }
            watch.onKey = { event in
                heard.keys.append(NCrumbKey(event))
                return true
            }
            var queue: [UInt16] = [2]
            watch.wait.post = { key, atStart in queue.insert(key.keyCode, at: atStart ? 0 : queue.count) }
            #expect(!watch.passes(try key(0, "a", in: window)))
            #expect(!watch.passes(try key(1, "s", in: window)))
            #expect(heard.keys.isEmpty)
            #expect(!watch.passes(try key(53, "", in: window)))
            #expect(heard.keys == [.escape])
            watch.wait.end(watch.wait.count)
            #expect(queue == [0, 1, 2])
        }

        @Test("a text under a floating list gets no key: the field takes the keyboard back first")
        func textBelow() throws {
            let window = makeWindow()
            let (watch, _) = makeWatch(in: window)
            defer { watch.stop() }
            let text = NSTextView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
            window.contentView?.addSubview(text)
            try #require(window.makeFirstResponder(text))
            watch.typing = false
            #expect(watch.passes(try key(0, "a", in: window)))
            var taken = 0
            watch.takeKeyboard = { taken += 1 }
            watch.crumb = CGRect(x: 0, y: 0, width: 30, height: 20)
            #expect(!watch.passes(try key(0, "a", in: window)))
            #expect(taken == 1 && watch.wait.isRunning)
        }

        @Test("another crumb of the bar is not outside of it")
        func otherCrumb() throws {
            let window = makeWindow()
            let (watch, heard) = makeWatch(in: window)
            defer { watch.stop() }
            watch.crumb = CGRect(x: 0, y: 0, width: 30, height: 20)
            let bar = NBreadcrumbsSpot()
            bar.rect = CGRect(x: 0, y: 0, width: 200, height: 22)
            watch.bar = bar
            #expect(watch.passes(try press(150, 10, in: window)))
            #expect(heard.left == 0)
            #expect(watch.passes(try press(250, 10, in: window)))
            #expect(heard.left == 1)
        }

        @Test("a press outside a floating list and its crumb leaves; without a crumb none does")
        func leaving() throws {
            let window = makeWindow()
            let (watch, heard) = makeWatch(in: window)
            defer { watch.stop() }
            watch.panel = CGRect(x: 0, y: 30, width: 100, height: 60)
            let (outside, inside) = (try press(200, 150, in: window), try press(50, 50, in: window))
            let crumb = try press(20, 15, in: window)
            #expect(watch.passes(outside))
            #expect(heard.left == 0)
            watch.room = CGPoint(x: 10, y: 5)
            watch.crumb = CGRect(x: 0, y: 0, width: 30, height: 20)
            #expect(watch.passes(inside))
            #expect(watch.passes(crumb))
            #expect(heard.left == 0)
            #expect(watch.passes(outside))
            #expect(heard.left == 1)
        }
    }
}
