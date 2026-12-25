import AppKit
import SwiftUI
import Testing

@testable import NibtreeUI

extension Windowed {
    /// The open layers of a window: which one hears a key or a press, and who gets the keyboard back.
    @Suite("Layers", .timeLimit(.minutes(2)))
    @MainActor
    struct LayersTests {
        @MainActor
        @Observable
        final class Model {
            var text = "feature/login"
            var isOpen = false
            var submitted = 0
        }

        private final class Closed {
            var names: [String] = []
        }

        private func popover(_ name: String, _ panel: CGRect, in window: NSWindow, _ closed: Closed) -> NPopoverWatch {
            let watch = NPopoverWatch()
            watch.panel = panel
            watch.start(in: window, remembering: false) { [weak watch] _ in
                closed.names.append(name)
                watch?.stop()
            }
            return watch
        }

        @Test("a press in an inner popover keeps the outer one, one in the outer closes the inner, one beside both")
        func presses() throws {
            let window = FrontWindow.showing(Color.clear)
            defer { window.leave() }
            let closed = Closed()
            let outer = popover("outer", CGRect(x: 0, y: 0, width: 100, height: 100), in: window, closed)
            var inner = popover("inner", CGRect(x: 120, y: 0, width: 100, height: 100), in: window, closed)
            defer {
                inner.stop()
                outer.stop()
            }
            let onInner = try window.mouse(.leftMouseDown, 150, 50)
            let onOuter = try window.mouse(.leftMouseDown, 50, 50)
            let beside = try window.mouse(.leftMouseDown, 300, 200)
            #expect(NLayers.passes(onInner))
            #expect(closed.names.isEmpty)
            #expect(NLayers.passes(onOuter))
            #expect(closed.names == ["inner"])
            inner = popover("inner", CGRect(x: 120, y: 0, width: 100, height: 100), in: window, closed)
            #expect(NLayers.passes(beside))
            #expect(closed.names == ["inner", "inner", "outer"])
        }

        @Test("Escape closes one at a time: a menu over a dialog over a popover")
        func escape() throws {
            let window = FrontWindow.showing(Color.clear)
            defer { window.leave() }
            let closed = Closed()
            let below = popover("popover", CGRect(x: 0, y: 0, width: 100, height: 100), in: window, closed)
            let (dialog, menu) = (NDialogWatch(), NMenuWatch())
            defer {
                menu.stop()
                dialog.stop()
                below.stop()
            }
            dialog.start(in: window, level: 900)
            dialog.onAction = { [weak dialog] _ in
                closed.names.append("dialog")
                dialog?.stop()
            }
            menu.start(
                in: window,
                onKey: { [weak menu] _ in
                    closed.names.append("menu")
                    menu?.stop()
                }, onLeave: {})
            let escape = try window.key(53)
            for _ in 0..<3 {
                #expect(!NLayers.passes(escape))
            }
            #expect(closed.names == ["menu", "dialog", "popover"])
            #expect(NLayers.passes(escape))
        }

        @Test("a press in a dialog leaves the popover under it open")
        func underDialog() throws {
            let window = FrontWindow.showing(Color.clear)
            defer { window.leave() }
            let closed = Closed()
            let below = popover("popover", CGRect(x: 0, y: 0, width: 100, height: 100), in: window, closed)
            let dialog = NDialogWatch()
            defer {
                dialog.stop()
                below.stop()
            }
            dialog.start(in: window, level: 900)
            let press = try window.mouse(.leftMouseDown, 300, 200)
            #expect(NLayers.passes(press))
            #expect(closed.names.isEmpty)
        }

        @Test("a window popover in a window popover shows, over it")
        func nested() async throws {
            let window = FrontWindow.showing(
                NPopover(open: .constant(true), label: "Outer", layer: .window) { _, _ in
                    Color.clear.frame(width: 40, height: 20)
                } content: {
                    NPopover(open: .constant(true), label: "Inner", layer: .window) { _, _ in
                        Color.clear.frame(width: 40, height: 20)
                    } content: {
                        Color.clear.frame(width: 60, height: 60)
                    }
                })
            defer { window.leave() }
            try await window.wait { NLayers.open(in: window).count == 2 }
            #expect(NLayers.open(in: window).count == 2)
        }

        private struct Page: View {
            @Bindable var model: Model

            var body: some View {
                NInput(value: $model.text, width: .fill, label: "Branch")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .overlay {
                        NDialog(
                            open: $model.isOpen, title: "Password", enterSubmits: true,
                            onsubmit: { model.submitted += 1 }
                        ) {
                            NInput(value: .constant("secret"), width: .fill, label: "Password")
                        }
                    }
            }
        }

        @Test("a dialog's first field gets the keyboard, Return in it submits, and the field before it has it again")
        func dialog() async throws {
            let model = Model()
            let window = FrontWindow.showing(Page(model: model))
            defer { window.leave() }
            try await window.press(CGPoint(x: 12, y: 14))
            window.editor?.setSelectedRange(NSRange(location: 3, length: 4))
            model.isOpen = true
            try await window.wait { window.editor?.string == "secret" }
            #expect(window.editor?.string == "secret")
            let enter = try window.key(36, "\r")
            #expect(!NLayers.passes(enter))
            #expect(model.submitted == 1)
            model.isOpen = false
            try await window.wait { window.editor?.string == "feature/login" }
            #expect(window.editor?.string == "feature/login")
            #expect(window.editor?.selectedRange() == NSRange(location: 3, length: 4))
        }

        @Test("Return and Escape belong to an input method that is composing")
        func composing() async throws {
            let model = Model()
            let window = FrontWindow.showing(Page(model: model))
            defer { window.leave() }
            model.isOpen = true
            try await window.wait { window.editor?.string == "secret" }
            let none = NSRange(location: NSNotFound, length: 0)
            window.editor?.setMarkedText("か", selectedRange: NSRange(location: 1, length: 0), replacementRange: none)
            let (enter, escape) = (try window.key(36, "\r"), try window.key(53))
            #expect(NLayers.passes(enter))
            #expect(NLayers.passes(escape))
            #expect(model.submitted == 0)
            #expect(model.isOpen)
            window.editor?.unmarkText()
        }

        @Test("Escape clears a filter in a dialog first, then closes the dialog")
        func filter() async throws {
            let model = Model()
            model.isOpen = true
            let window = FrontWindow.showing(
                NDialog(open: Bindable(model).isOpen, title: "Keyboard Shortcuts") {
                    NSearchField(value: Bindable(model).text, label: "Filter", autofocus: true, width: .fill)
                })
            defer { window.leave() }
            try await window.wait { window.editor?.string == "feature/login" }
            let escape = try window.key(53)
            #expect(NLayers.passes(escape))
            window.editor?.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
            try await window.settle()
            #expect(model.text.isEmpty)
            #expect(model.isOpen)
            #expect(!NLayers.passes(escape))
            #expect(!model.isOpen)
        }
    }
}
