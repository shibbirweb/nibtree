import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// dialogKeys.ts's keys and dialogMove.ts's places.
@Suite("Dialog logic")
struct DialogLogicTests {
    private func action(
        _ key: NDialogKey, command: Bool = false, other: Bool = false, _ options: NDialogKey.Options
    ) -> NDialogKey.Action? {
        key.action(held: NDialogKey.Held(command: command, other: other), options: options)
    }

    @Test("Escape closes a dismissible dialog only")
    func escape() {
        #expect(action(.escape, NDialogKey.Options()) == .close)
        #expect(action(.escape, NDialogKey.Options(dismissible: false)) == nil)
    }

    @Test("Cmd+Return submits when there is something to submit")
    func commandReturn() {
        #expect(action(.enter, command: true, NDialogKey.Options(canSubmit: true)) == .submit)
        #expect(action(.enter, command: true, NDialogKey.Options()) == nil)
    }

    @Test("a plain Return submits only with enterSubmits, in a one-line field")
    func plainReturn() {
        let prompt = NDialogKey.Options(canSubmit: true, enterSubmits: true, inLineField: true)
        #expect(action(.enter, prompt) == .submit)
        #expect(action(.enter, other: true, prompt) == nil)
        #expect(action(.enter, NDialogKey.Options(canSubmit: true, enterSubmits: true)) == nil)
        #expect(action(.enter, NDialogKey.Options(canSubmit: true, inLineField: true)) == nil)
        let question = NDialogKey.Options(canSubmit: true, returnSubmits: true)
        #expect(action(.enter, question) == .submit)
        #expect(action(.enter, other: true, question) == nil)
        #expect(action(.enter, NDialogKey.Options(canSubmit: true, returnSubmits: true, inText: true)) == nil)
    }

    @Test("an urgent dialog keeps the app's shortcuts, not the keys that edit text")
    func shortcuts() {
        #expect(NDialogKey.isShortcut(typed: "p", command: true, control: false))
        #expect(NDialogKey.isShortcut(typed: "\r", command: true, control: false))
        #expect(NDialogKey.isShortcut(typed: "\t", command: false, control: true))
        #expect(!NDialogKey.isShortcut(typed: "V", command: true, control: false))
        #expect(!NDialogKey.isShortcut(typed: "\u{F702}", command: true, control: false))
        #expect(!NDialogKey.isShortcut(typed: "\u{7F}", command: true, control: false))
        #expect(!NDialogKey.isShortcut(typed: "a", command: false, control: true))
        #expect(!NDialogKey.isShortcut(typed: "p", command: false, control: false))
    }

    @Test("a move adds to the offset it began with, and keeps part of the dialog in the room")
    func moves() {
        let start = NDialogMove(
            offset: CGSize(width: 10, height: 5), box: CGRect(x: 300, y: 100, width: 400, height: 200))
        let room = CGSize(width: 1000, height: 800)
        let moved = { (x: CGFloat, y: CGFloat) in
            start.moved(by: CGSize(width: x, height: y), room: room, keepVisible: 60)
        }
        #expect(moved(20, 30) == CGSize(width: 30, height: 35))
        #expect(moved(-2000, -2000) == CGSize(width: -630, height: -95))
        #expect(moved(2000, 2000) == CGSize(width: 650, height: 645))
    }
}

/// Dialog.svelte's sizes and dialogLayout.ts's places.
@Suite("Dialog look")
@MainActor
struct DialogLookTests {
    private let room = CGSize(width: 1000, height: 800)

    private func look(
        _ variant: NDialogVariant, width: NDialogWidth? = nil, urgent: Bool = false
    ) -> NDialogLook {
        NDialogLook(title: "Title", variant: variant, width: width, urgent: urgent)
    }

    @Test("each variant has its own width, and leaves room at the window's sides")
    func widths() {
        #expect(look(.message).width(in: room) == 460)
        #expect(look(.form).width(in: room) == 520)
        #expect(look(.panel).width(in: room) == 620)
        #expect(look(.view).width(in: room) == 968)
        #expect(look(.split, width: .full).width(in: room) == 760)
        #expect(look(.message, width: .xlarge).width(in: room) == 760)
        #expect(look(.message).width(in: CGSize(width: 300, height: 800)) == 268)
    }

    @Test("a form and a panel stop at a share of the window's height; a view and a split dialog have their own")
    func heights() {
        #expect(look(.message).height(in: room) == nil)
        #expect(look(.form).height(in: room) == 640)
        #expect(look(.panel).height(in: room) == 672)
        #expect(look(.split).height(in: room) == 520)
        #expect(look(.view).height(in: room) == 752)
        #expect(look(.view).height(in: CGSize(width: 1000, height: 1200)) == 820)
    }

    @Test("it is centered across, near the top; a view is in the middle")
    func places() {
        let size = CGSize(width: 400, height: 200)
        #expect(look(.message).box(size, in: room).minX == 300)
        #expect(abs(look(.message).box(size, in: room).minY - 112) < 0.001)
        #expect(look(.form).box(size, in: room).minY == 80)
        #expect(look(.view).box(size, in: room).minY == 300)
    }

    @Test("a question is over a form, and an urgent dialog over every other")
    func layers() {
        #expect(look(.message).layer > look(.panel).layer)
        #expect(look(.panel).layer > look(.form).layer)
        #expect(look(.form, urgent: true).layer > look(.message).layer)
    }
}

extension Windowed {
    /// A dialog's column, its keys and the keyboard it borrows. The windows are the tests' own and never on screen.
    @Suite("Dialog in a window")
    @MainActor
    struct DialogWindowTests {
        private func size(_ view: some View) -> CGSize {
            NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: 400, height: 300))
        }

        private func makeWindow() -> (window: NSWindow, field: NSTextField) {
            let window = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            let field = NSTextField(frame: CGRect(x: 0, y: 0, width: 200, height: 24))
            window.contentView?.addSubview(field)
            return (window, field)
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

        @MainActor
        private final class Heard {
            var actions: [NDialogKey.Action] = []
        }

        private func listen(_ watch: NDialogWatch, _ options: NDialogKey.Options = NDialogKey.Options()) -> Heard {
            let heard = Heard()
            watch.options = options
            watch.onAction = { heard.actions.append($0) }
            return heard
        }

        @Test("open, it takes the whole room")
        func room() {
            let dialog = NDialog(open: .constant(true), title: "Stash your changes?") {
                Color.clear.frame(height: 20)
            }
            #expect(size(dialog) == CGSize(width: 400, height: 300))
        }

        @Test("an empty footer takes no room; a button gets the variant's margin above it")
        func foot() {
            let look = NDialogLook(title: "Title", variant: .message, width: nil, urgent: false)
            let empty = NDialogFoot(look: look) { EmptyView() }
            let button = NDialogFoot(look: look) {
                Color.clear.frame(width: 60, height: 28).layoutValue(key: NDialogPart.self, value: .actions)
            }
            #expect(size(empty).height == 0)
            #expect(size(button).height == 28 + GMDialogTokens.actionsTop)
        }

        /// Measures a dialog's column, as the room's layout does.
        private struct Column: Layout {
            let flow: NDialogFlow
            let most: CGFloat?
            let heard: Measures

            final class Measures: @unchecked Sendable {
                var last: NDialogFlow.Measured?
            }

            func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
                let measured = flow.measure(subviews, width: 400, height: most)
                heard.last = measured
                return CGSize(width: 400, height: measured.height)
            }

            func placeSubviews(
                in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
            ) {}
        }

        @Test("the body gives way when the column has less room, and says so")
        func column() throws {
            let look = NDialogLook(title: "Title", variant: .form, width: nil, urgent: false)
            let flow = NDialogFlow(look: look, drawsTitle: true, scrolls: false)
            func measured(_ most: CGFloat?) throws -> NDialogFlow.Measured {
                let heard = Column.Measures()
                let column = Column(flow: flow, most: most, heard: heard) {
                    Color.clear.frame(height: 200).layoutValue(key: NDialogPart.self, value: .body)
                    Color.clear.frame(width: 60, height: 28).layoutValue(key: NDialogPart.self, value: .actions)
                }
                _ = size(column)
                return try #require(heard.last)
            }
            let free = try measured(nil)
            let tight = try measured(free.height - 50)
            #expect(free.body.box.height == 200)
            #expect(!free.overflows)
            #expect(free.places.title != nil)
            #expect(free.foot.box.minY == free.body.box.maxY)
            #expect(abs(tight.body.box.height - 150) < 0.001)
            #expect(tight.overflows)
        }

        @Test("its keys stop there; the others go on, but not to the app's shortcuts when it is urgent")
        func keys() throws {
            let (window, _) = makeWindow()
            let watch = NDialogWatch()
            watch.start(in: window, level: 900)
            defer { watch.stop() }
            let heard = listen(watch, NDialogKey.Options(canSubmit: true))
            let escapeKey = try key(53, in: window)
            let submitKey = try key(36, "\r", .command, in: window)
            let letterKey = try key(35, "p", in: window)
            let shortcutKey = try key(35, "p", .command, in: window)
            #expect(!watch.passes(escapeKey))
            #expect(!watch.passes(submitKey))
            #expect(heard.actions == [.close, .submit])
            #expect(watch.passes(letterKey))
            #expect(watch.passes(shortcutKey))
            watch.urgent = true
            #expect(watch.passes(letterKey))
            #expect(!watch.passes(shortcutKey))
        }

        @Test("Return in a one-line field submits with enterSubmits")
        func lineField() throws {
            let (window, field) = makeWindow()
            let watch = NDialogWatch()
            watch.start(in: window, level: 900)
            defer { watch.stop() }
            let heard = listen(watch, NDialogKey.Options(canSubmit: true, enterSubmits: true))
            let returnKey = try key(36, "\r", in: window)
            #expect(watch.passes(returnKey))
            window.makeFirstResponder(field)
            #expect(!watch.passes(returnKey))
            #expect(heard.actions == [.submit])
        }

        @Test("a key goes to the layer on top: a menu over the dialog, or an urgent one opened before it")
        func layers() throws {
            let (window, _) = makeWindow()
            let (urgent, form, menu) = (NDialogWatch(), NDialogWatch(), NMenuWatch())
            defer {
                menu.stop()
                form.stop()
                urgent.stop()
            }
            let escapeKey = try key(53, in: window)
            urgent.start(in: window, level: 950)
            form.start(in: window, level: 850)
            let (first, second) = (listen(urgent), listen(form))
            #expect(form.passes(escapeKey))
            #expect(!urgent.passes(escapeKey))
            urgent.stop()
            menu.start(in: window, onKey: { _ in }, onLeave: {})
            #expect(form.passes(escapeKey))
            menu.stop()
            #expect(!form.passes(escapeKey))
            #expect(first.actions == [.close])
            #expect(second.actions == [.close])
        }

        @Test("it takes the keyboard from the view that had it, and gives it back")
        func keyboard() {
            let (window, field) = makeWindow()
            window.makeFirstResponder(field)
            let watch = NDialogWatch()
            watch.start(in: window, level: 900)
            #expect(field.currentEditor() == nil)
            watch.stop()
            watch.keyboard.giveBack()
            #expect(field.currentEditor() != nil)
        }
    }
}
