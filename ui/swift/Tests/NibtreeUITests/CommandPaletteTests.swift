import AppKit
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// logic/paletteHighlight.svelte.ts: which row is highlighted, and what the keys do.
@Suite("CommandPalette highlight")
struct CommandPaletteHighlightTests {
    /// Items named by letter; an upper case one is disabled.
    private func items(_ names: String) -> [NPaletteItem] {
        names.map { NPaletteItem(id: $0.lowercased(), title: String($0), disabled: $0.isUppercase) }
    }

    private func start(_ names: String, preferred: String? = nil) -> NPaletteHighlight {
        NPaletteHighlight().updated(items: items(names), query: "", preferred: preferred)
    }

    @Test("a new query highlights the preferred row, else the first that can be picked")
    func fresh() {
        #expect(start("abc").index == 0)
        #expect(start("Abc").index == 1)
        #expect(start("abc", preferred: "b").index == 1)
        #expect(start("aBc", preferred: "b").index == 0)
        #expect(start("abc", preferred: "z").index == 0)
        #expect(start("AB").index == -1)
        #expect(start("").index == -1)
    }

    @Test("asked again with the same items it stays as it is")
    func settled() {
        for names in ["abc", "Abc", "AB", ""] {
            let first = start(names, preferred: "b")
            #expect(first.updated(items: items(names), query: "", preferred: "b") == first)
        }
    }

    @Test("items that refresh for the same query keep the same item highlighted")
    func refreshed() {
        let second = start("abc").moved(to: 1, items: items("abc"))
        #expect(second.updated(items: items("xabc"), query: "", preferred: nil).index == 2)
        #expect(second.updated(items: items("xabc"), query: "q", preferred: nil).index == 0)
    }

    @Test("when the highlighted item went, the highlight stays at its place")
    func removed() {
        let last = start("abc").moved(to: 2, items: items("abc"))
        #expect(last.updated(items: items("ab"), query: "", preferred: nil).index == 1)
        let second = start("abc").moved(to: 1, items: items("abc"))
        #expect(second.updated(items: items("ac"), query: "", preferred: nil).index == 1)
        #expect(second.updated(items: [], query: "", preferred: nil).index == -1)
    }

    @Test("steps skip disabled rows and wrap around, page steps stop at the ends")
    func steps() {
        let list = items("aBcd")
        let first = start("aBcd")
        #expect(first.stepped(by: 1, items: list).index == 2)
        #expect(first.stepped(by: -1, items: list).index == 3)
        #expect(first.stepped(by: 10, items: list).index == 3)
        #expect(first.stepped(by: 10, items: list).stepped(by: 1, items: list).index == 0)
        #expect(start("AB").stepped(by: 1, items: items("AB")).index == -1)
    }

    @Test("with the caller's own list only Escape is the palette's")
    func keys() {
        #expect(NCrumbKey.down.paletteAction(ownList: false, highlighted: 0) == .step(1))
        #expect(NCrumbKey.pageUp.paletteAction(ownList: false, highlighted: 0) == .step(-10))
        #expect(NCrumbKey.enter.paletteAction(ownList: false, highlighted: 0) == .pick)
        #expect(NCrumbKey.enter.paletteAction(ownList: false, highlighted: -1) == nil)
        #expect(NCrumbKey.home.paletteAction(ownList: false, highlighted: 0) == nil)
        #expect(NCrumbKey.tab.paletteAction(ownList: false, highlighted: 0) == nil)
        #expect(NCrumbKey.escape.paletteAction(ownList: true, highlighted: -1) == .close)
        #expect(NCrumbKey.down.paletteAction(ownList: true, highlighted: 0) == nil)
        #expect(NCrumbKey.enter.paletteAction(ownList: true, highlighted: 0) == nil)
    }
}

/// The sizes and lines of CommandPalette.svelte.
@Suite("CommandPalette look")
@MainActor
struct CommandPaletteLookTests {
    private let room = CGSize(width: 1000, height: 800)

    private func look(
        _ sections: [String?] = [], status: String = "", fieldSize: NCommandPaletteFieldSize = .normal,
        size: NCommandPaletteSize = .normal
    ) -> NCommandPaletteLook {
        let items = sections.enumerated().map { index, section in
            NPaletteItem(id: "\(index)", title: "row \(index)", section: section)
        }
        return NCommandPaletteLook(
            items: items, placeholder: "", status: status, statusTone: .faint, emptyText: "Nothing found",
            fieldSize: fieldSize, size: size)
    }

    @Test("a title goes before the first item of each section")
    func sections() {
        let ids = look(["Files", "Files", nil, "Files", "", "Symbols"]).lines.map(\.id)
        #expect(
            ids == [
                "section 0", "item 0", "item 1", "item 2", "section 3", "item 3", "item 4", "section 5", "item 5",
            ])
    }

    @Test("the list is as high as its lines, and scrolls past its share of the room")
    func height() {
        let few = look([nil, nil, nil])
        #expect(few.listHeight == 86)
        #expect(!few.scrolls(in: room))
        #expect(look().listHeight == 34)
        let many = look(Array(repeating: nil, count: 18))
        #expect(many.listCap(in: room) == GMCommandPaletteTokens.maxHeight)
        #expect(many.scrolls(in: room))
        #expect(few.listCap(in: CGSize(width: 1000, height: 100)) == 60)
        #expect(few.scrolls(in: CGSize(width: 1000, height: 100)))
    }

    @Test("a wide palette is wider and lower, a narrow room makes both narrower")
    func places() {
        #expect(look().width(in: room) == 620)
        #expect(look().top(in: room) == 8)
        #expect(look(size: .wide).width(in: room) == 720)
        #expect(look(size: .wide).top(in: room) == 96)
        #expect(look(size: .wide).width(in: CGSize(width: 400, height: 800)) == 368)
    }

    @Test("the field's height, where compact wins over wide")
    func fields() {
        #expect(look().fieldHeight == 38)
        #expect(look(size: .wide).fieldHeight == 40)
        #expect(look(fieldSize: .compact).fieldHeight == 34)
        #expect(look(fieldSize: .compact, size: .wide).fieldHeight == 34)
    }

    @Test("no status takes no room")
    func status() {
        #expect(look().status == nil)
        #expect(look(status: "4 files").status?.text == "4 files")
    }

    @Test("hints go on to another line when one is too short")
    func hints() {
        let sizes = [CGSize(width: 50, height: 15), CGSize(width: 40, height: 18), CGSize(width: 60, height: 15)]
        let one = NCommandPaletteHints.flow(sizes, width: 178)
        #expect(one.height == 18)
        #expect(one.boxes.map(\.minX) == [0, 64, 118])
        #expect(one.boxes.map(\.height) == [18, 18, 18])
        let two = NCommandPaletteHints.flow(sizes, width: 177)
        #expect(two.height == 37)
        #expect(two.boxes[2] == CGRect(x: 0, y: 22, width: 60, height: 15))
        #expect(NCommandPaletteHints.flow([], width: 100).height == 0)
    }
}

extension Windowed {
    /// What an open palette hears. The window is the test's own and never on screen.
    @Suite("CommandPalette keys")
    @MainActor
    struct CommandPaletteWatchTests {
        private func key(_ code: UInt16, in window: NSWindow) throws -> NSEvent {
            try #require(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, characters: "",
                    charactersIgnoringModifiers: "", isARepeat: false, keyCode: code))
        }

        @Test("its keys stop there, but not while a menu is over it")
        func keys() throws {
            let window = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            let watch = NCommandPaletteWatch()
            watch.start(in: window)
            defer { watch.stop() }
            watch.typing = true
            watch.onKey = { NCrumbKey($0) == .down }
            let (down, letter) = (try key(125, in: window), try key(0, in: window))
            #expect(!watch.passes(down))
            #expect(watch.passes(letter))
            let menu = NCommandPaletteWatch()
            NLayers.open(menu, in: window)
            #expect(watch.passes(down))
            NLayers.close(menu)
            #expect(!watch.passes(down))
        }

        @Test("in a field of the caller only the caller hears the keys")
        func otherField() throws {
            let window = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            let field = NSTextField(string: "amber")
            window.contentView?.addSubview(field)
            let watch = NCommandPaletteWatch()
            watch.start(in: window)
            defer { watch.stop() }
            watch.onKey = { _ in true }
            watch.onOtherKey = { NCrumbKey($0) == .escape }
            try #require(window.makeFirstResponder(field))
            #expect(watch.editor != nil)
            #expect(watch.passes(try key(125, in: window)))
            #expect(!watch.passes(try key(53, in: window)))
            watch.typing = true
            #expect(!watch.passes(try key(125, in: window)))
        }

        @Test("while the field is on its way keys wait, and Escape closes")
        func waits() throws {
            let window = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            let watch = NCommandPaletteWatch()
            watch.start(in: window, selects: false)
            defer { watch.stop() }
            var keys: [UInt16] = []
            watch.onKey = { event in
                keys.append(event.keyCode)
                return true
            }
            let (letter, escape) = (try key(0, in: window), try key(53, in: window))
            #expect(!watch.passes(letter))
            #expect(keys.isEmpty)
            #expect(!watch.passes(escape))
            #expect(keys == [53])
        }

        @Test("the keys that waited come before one that is in the queue already, and only their own wait ends")
        func order() throws {
            let window = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            let watch = NCommandPaletteWatch()
            watch.start(in: window, selects: false)
            let first = watch.waits
            watch.stop()
            watch.start(in: window, selects: false)
            defer { watch.stop() }
            let keys = (try key(0, in: window), try key(1, in: window))
            #expect(!watch.passes(keys.0))
            // The time of the first opening is up.
            watch.endWaiting(first)
            #expect(!watch.passes(keys.1))
            var queue: [UInt16] = [2]
            watch.post = { key, atStart in queue.insert(key.keyCode, at: atStart ? 0 : queue.count) }
            watch.endWaiting(watch.waits)
            #expect(queue == [0, 1, 2])
        }
    }
}

@Suite("CommandPalette with a list of its own")
struct CommandPaletteListTests {
    @Test("the arrows and Return go to the list, Return with the keys that are held")
    func input() {
        #expect(NCrumbKey.down.listInput([]) == NListInput(key: .step(.down)))
        // Ctrl+N is Down already.
        #expect(NCrumbKey.up.listInput(.control) == NListInput(key: .step(.up)))
        #expect(NCrumbKey.enter.listInput([.shift]) == NListInput(key: .enter, shift: true))
        #expect(NCrumbKey.enter.listInput([.command]) == NListInput(key: .enter, command: true))
        for key in [NCrumbKey.home, .end, .escape, .tab] {
            #expect(key.listInput([]) == nil)
        }
    }
}
