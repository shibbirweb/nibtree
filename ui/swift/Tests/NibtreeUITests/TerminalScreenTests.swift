import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// TerminalScreen.svelte's flexbox rules.
@Suite("TerminalScreen")
struct TerminalScreenTests {
    @Test("the terminal lies inside the host's padding, with none at the right")
    func element() {
        let box = NTerminalScreenPlan.element(in: CGSize(width: 400, height: 200))
        #expect(box == CGRect(x: 12, y: 4, width: 388, height: 194))
        #expect(NTerminalScreenPlan.element(in: .zero).size == .zero)
    }

    @Test("the failed parts are centered as one column, a gap apart")
    func failed() {
        let column = NTerminalScreenPlan.failed(height: 200, icon: 16, message: 14, detail: 28, retry: 24)
        #expect(column == NTerminalScreenPlan.Column(icon: 50, message: 72, detail: 92, retry: 126))
    }

    @Test("a missing detail or button takes no gap, an empty message does")
    func missing() {
        let message = NTerminalScreenPlan.failed(height: 100, icon: 16, message: 14, detail: nil, retry: nil)
        #expect(message == NTerminalScreenPlan.Column(icon: 32, message: 54))
        let empty = NTerminalScreenPlan.failed(height: 100, icon: 16, message: 0, detail: nil, retry: 24)
        #expect(empty == NTerminalScreenPlan.Column(icon: 24, message: 46, retry: 52))
    }

    @Test("a column too tall for the screen reaches past both ends alike")
    func tall() {
        let column = NTerminalScreenPlan.failed(height: 30, icon: 16, message: 28, detail: nil, retry: nil)
        #expect(column.icon == -10)
        #expect(column.message + 28 == 40)
    }

    @Test("the spinner and the message are centered as one row")
    func starting() {
        let size = CGSize(width: 200, height: 100)
        let row = NTerminalScreenPlan.starting(in: size, spinner: 10, message: CGSize(width: 82, height: 14))
        #expect(row == NTerminalScreenPlan.Row(spinner: CGPoint(x: 50, y: 45), message: CGPoint(x: 68, y: 43)))
        let bare = NTerminalScreenPlan.starting(in: size, spinner: 10, message: .zero)
        #expect(bare.spinner == CGPoint(x: 91, y: 45))
    }

    @Test("the words keep the padding, and the detail stays readable on a wide screen")
    func rooms() {
        #expect(NTerminalScreenPlan.messageRoom(width: 300) == 268)
        #expect(NTerminalScreenPlan.detailRoom(width: 300) == 268)
        #expect(NTerminalScreenPlan.messageRoom(width: 900) == 868)
        #expect(NTerminalScreenPlan.detailRoom(width: 900) == GMTerminalViewTokens.messageMaxWidth)
        #expect(NTerminalScreenPlan.startingRoom(width: 100, spinner: 10) == 82)
        #expect(NTerminalScreenPlan.messageRoom(width: 10) == 0)
    }

    @Test("only the failed state has a detail and reads its words itself")
    @MainActor
    func words() {
        let failed = NTerminalScreenLook(status: .failed, message: "No shell", detail: "Not found")
        #expect(failed.spoken(detail: true) == "No shell, Not found")
        #expect(failed.spoken(detail: false) == "No shell")
        let starting = NTerminalScreenLook(status: .starting, message: "Starting", detail: "Not found")
        #expect(starting.detail == nil)
        #expect(starting.spoken(detail: true).isEmpty)
        #expect(NTerminalScreenLook(status: .ready, message: "Ready", detail: "").message == nil)
        #expect(NTerminalScreenLook(status: .failed, message: "", detail: "").message == nil)
    }
}

/// The terminal's element. The windows are the tests' own and never on screen.
extension Windowed {
    @Suite("TerminalScreen element")
    @MainActor
    struct TerminalScreenElementTests {
        private final class Terminal: NSView, NTerminalSurface {
            var ligatures = false
        }

        @MainActor
        private final class Log {
            var element: NSView?
            var focused = 0
        }

        private func window(_ content: NSView) -> NSWindow {
            let window = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 300, height: 100), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = content
            return window
        }

        @Test("a terminal gets the screen's ligatures, when it comes and when they change")
        func ligatures() {
            let element = NTerminalScreenElement(onready: { _ in nil })
            let terminal = Terminal()
            element.ligatures = true
            element.addSubview(terminal)
            #expect(terminal.ligatures)
            element.ligatures = false
            #expect(!terminal.ligatures)
        }

        @Test("the app gets an element inside the padding")
        func mounted() async throws {
            let log = Log()
            let screen = NTerminalScreen(onready: { view in
                log.element = view
                return nil
            })
            let holder = window(NSHostingView(rootView: screen.frame(width: 300, height: 100)))
            holder.layoutIfNeeded()
            try await Task.sleep(for: .milliseconds(300))
            #expect(log.element?.frame.size == CGSize(width: 288, height: 94))
        }

        @Test("only a view on the screen that takes the keyboard is heard")
        func focus() async throws {
            let log = Log()
            let content = NSView(frame: CGRect(x: 0, y: 0, width: 300, height: 100))
            let (inside, outside) = (NSTextView(), NSTextView())
            inside.frame = CGRect(x: 10, y: 10, width: 80, height: 40)
            outside.frame = CGRect(x: 200, y: 10, width: 80, height: 40)
            let ear = NTerminalScreenFocusView(frame: CGRect(x: 0, y: 0, width: 150, height: 100))
            ear.onfocusin = { log.focused += 1 }
            for view in [inside, outside, ear] {
                content.addSubview(view)
            }
            let holder = window(content)
            holder.makeFirstResponder(outside)
            try await Task.sleep(for: .milliseconds(100))
            #expect(log.focused == 0)
            holder.makeFirstResponder(inside)
            try await Task.sleep(for: .milliseconds(100))
            #expect(log.focused == 1)
            ear.stop()
        }
    }
}
