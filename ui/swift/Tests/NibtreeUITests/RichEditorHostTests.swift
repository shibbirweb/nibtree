import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// RichEditorHost.svelte's `.status` and `.notice` boxes, and `.md-body`'s column.
@Suite("RichEditorHost lines")
@MainActor
struct RichEditorHostLineTests {
    private func flow(_ status: String, _ notice: String, width: CGFloat = 500) -> NRichEditorHostLook.Flow {
        NRichEditorHostLook(status: status, notice: notice).flow(width: width)
    }

    /// One line of the notice in its padding and border.
    private var noticeHeight: CGFloat {
        NTextMetrics.lineBox(NTypography.FontKey(GMTextStyles.small), lineHeight: nil).height + 2 * 9
    }

    private var statusHeight: CGFloat {
        NTextMetrics.lineBox(NTypography.FontKey(GMTextStyles.body), lineHeight: nil).height
    }

    @Test("without a status and a notice the document starts at the top")
    func none() {
        #expect(flow("", "") == NRichEditorHostLook.Flow())
    }

    @Test("a status has its margins around it")
    func status() {
        let flow = flow("Loading...", "")
        #expect(flow.status == CGRect(x: 24, y: 16, width: 452, height: statusHeight))
        #expect(flow.height == statusHeight + 32)
    }

    @Test("a notice is as wide as the page, up to its limit, then in the middle")
    func notice() {
        #expect(flow("", "Read-only").notice == CGRect(x: 0, y: 12, width: 500, height: noticeHeight))
        let wide = flow("", "Read-only", width: 1000)
        #expect(wide.notice == CGRect(x: 40, y: 12, width: 920, height: noticeHeight))
        #expect(wide.height == 12 + noticeHeight)
    }

    @Test("the margins between the status and the notice join")
    func both() {
        let flow = flow("Loading...", "Read-only")
        #expect(flow.notice.minY == flow.status.maxY + 16)
        #expect(flow.height == flow.notice.maxY)
    }

    @Test("long words wrap, and a page with no room does not break")
    func wraps() {
        let words = "This file is read-only since it is outside the repository"
        #expect(flow("", words, width: 160).notice.height > noticeHeight)
        #expect(flow("", words, width: 0).notice.width == 0)
    }

    @Test("an editor gets the document's column")
    func column() {
        let narrow = NRichEditorHostLook.column(width: 500)
        #expect(narrow.left == 32 && narrow.width == 436)
        let wide = NRichEditorHostLook.column(width: 1000)
        #expect(wide.left == 72 && wide.width == 856)
        #expect(NRichEditorHostLook.column(width: 40).width == 0)
    }

    @Test("VoiceOver reads both lines")
    func spoken() {
        #expect(NRichEditorHostLook(status: "Loading", notice: "Read-only").spoken == "Loading\nRead-only")
        #expect(NRichEditorHostLook(status: "", notice: "").spoken.isEmpty)
    }

    @Test("a key that comes twice is asked once")
    func keys() throws {
        let core = NRichEditorHostCore()
        var asked = 0
        core.handlers.onkeydown = { _ in
            asked += 1
            return true
        }
        let event = try #require(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 5, windowNumber: 0,
                context: nil, characters: "s", charactersIgnoringModifiers: "s", isARepeat: false, keyCode: 1))
        #expect(core.key(event))
        #expect(!core.key(event))
        #expect(asked == 1)
    }
}

/// The page in a window. The windows are the tests' own and never on screen.
extension Windowed {
    @Suite("RichEditorHost page")
    @MainActor
    struct RichEditorHostPageTests {
        @MainActor
        private final class Log {
            var element: NSView?
            var told = 0
        }

        private func window(_ content: some View) -> NSWindow {
            let window = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 500, height: 200), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = NSHostingView(rootView: content.frame(width: 500, height: 200))
            window.layoutIfNeeded()
            return window
        }

        /// The element is told, and the page lays itself out again, on later turns of the main queue.
        private func settle() async throws {
            try await Task.sleep(for: .milliseconds(300))
        }

        @Test("the app gets one element, in the document's column, that grows with what is in it")
        func element() async throws {
            let log = Log()
            let host = NRichEditorHost(label: "Notes", onready: { element in
                log.told += 1
                log.element = element
                element.addSubview(NSView(frame: CGRect(x: 0, y: 0, width: 100, height: 50)))
            })
            let holder = window(host)
            try await settle()
            holder.layoutIfNeeded()
            let element = try #require(log.element)
            #expect(log.told == 1)
            #expect(element.frame.width == 436)
            #expect(element.frame.height == 50)
            element.subviews.first?.setFrameSize(CGSize(width: 100, height: 400))
            try await settle()
            holder.layoutIfNeeded()
            #expect(element.frame.height == 400)
        }

        @Test("the control scrolls the page and gives it the keyboard")
        func control() async throws {
            let control = NRichEditorHostControl()
            control.scroll(to: 120)
            let host = NRichEditorHost(label: "Notes", onready: { element in
                element.addSubview(NSView(frame: CGRect(x: 0, y: 0, width: 100, height: 900)))
            })
            let holder = window(host.control(control))
            try await settle()
            holder.layoutIfNeeded()
            control.scroll(to: 120)
            try await settle()
            #expect(control.top == 120)
            control.focus()
            #expect(holder.firstResponder === control.view)
        }
    }
}
