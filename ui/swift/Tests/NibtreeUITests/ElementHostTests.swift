import AppKit
import SwiftUI
import Testing

@testable import NibtreeUI

/// ElementHost.svelte's box rules, which `NElementHostLayout` follows.
@Suite("ElementHost box")
struct ElementHostBoxTests {
    private let inside = CGSize(width: 90, height: 40)

    private func size(
        _ fill: NElementHostFill, width: CGFloat?, height: CGFloat?, stretch: Bool = false, hidden: Bool = false
    ) -> CGSize {
        NElementHostBox(fill: fill, stretch: stretch, hidden: hidden)
            .size(offer: ProposedViewSize(width: width, height: height)) { inside }
    }

    @Test("without a fill it is as wide as offered and as high as its content")
    func content() {
        #expect(size(.none, width: 300, height: 200) == CGSize(width: 300, height: 40))
        #expect(size(.none, width: 50, height: nil) == CGSize(width: 50, height: 40))
        #expect(size(.none, width: nil, height: nil) == inside)
    }

    @Test("a growing one starts from nothing in a column and takes what it is given")
    func grow() {
        #expect(size(.grow, width: 300, height: nil) == CGSize(width: 300, height: 0))
        #expect(size(.grow, width: 300, height: 25) == CGSize(width: 300, height: 25))
        #expect(size(.grow, width: nil, height: nil) == inside)
    }

    @Test("a covering one takes the room on offer and asks for none")
    func cover() {
        #expect(size(.cover, width: 300, height: 200) == CGSize(width: 300, height: 200))
        #expect(size(.cover, width: nil, height: nil) == .zero)
    }

    @Test("a hidden one takes no room, whatever its fill")
    func hidden() {
        for fill in NElementHostFill.allCases {
            #expect(size(fill, width: 300, height: 200, hidden: true) == .zero)
        }
    }

    @Test("stretched children share the height, others keep their own")
    func heights() {
        let stretched = NElementHostBox(fill: .grow, stretch: true, hidden: false)
        let plain = NElementHostBox(fill: .grow, stretch: false, hidden: false)
        #expect(stretched.heights(natural: [10, 90], in: 60) == [30, 30])
        #expect(stretched.heights(natural: [], in: 60).isEmpty)
        #expect(plain.heights(natural: [10, 90], in: 60) == [10, 90])
        #expect(size(.none, width: 300, height: nil, stretch: true) == CGSize(width: 300, height: 0))
    }
}

/// The element the app gets. The windows are the tests' own and never on screen.
extension Windowed {
    @Suite("ElementHost element")
    @MainActor
    struct ElementHostElementTests {
        /// What the app was told, in order.
        @MainActor
        private final class Log {
            var events: [String] = []
            var element: NSView?
        }

        private func window(_ content: NSView) -> NSWindow {
            let window = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 300, height: 100), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            window.contentView = content
            return window
        }

        private func element(_ log: Log) -> NElementView {
            NElementView { view in
                log.events.append("ready")
                log.element = view
                return { log.events.append("cleanup") }
            }
        }

        /// The element is told, and its cleanup runs, on a later turn of the main queue.
        private func settle() async throws {
            try await Task.sleep(for: .milliseconds(300))
        }

        @Test("the app gets the element once, and its cleanup runs when the element goes")
        func once() async throws {
            let log = Log()
            let view = element(log)
            let first = window(view)
            #expect(log.events.isEmpty)
            try await settle()
            #expect(log.events == ["ready"])
            #expect(log.element === view)
            first.contentView = NSView()
            let second = window(view)
            try await settle()
            #expect(log.events == ["ready"])
            view.close()
            view.close()
            try await settle()
            #expect(log.events == ["ready", "cleanup"])
            #expect(second.contentView === view)
        }

        @Test("an element that goes before the app was told stays untold")
        func early() async throws {
            let log = Log()
            let view = element(log)
            let holder = window(view)
            view.close()
            try await settle()
            #expect(log.events.isEmpty)
            #expect(holder.contentView === view)
        }

        @Test("a host in a window hands out an element as big as its box")
        func hosted() async throws {
            let log = Log()
            let host = NElementHost(fill: .grow, onready: { view in
                log.element = view
                return nil
            })
            let holder = window(NSHostingView(rootView: host.frame(width: 300, height: 100)))
            holder.layoutIfNeeded()
            try await settle()
            #expect(log.element?.frame.size == CGSize(width: 300, height: 100))
        }

        @Test("the extent is the right and the lowest edge of the mounted views")
        func extent() {
            let view = element(Log())
            #expect(view.extent == .zero)
            view.addSubview(NSView(frame: CGRect(x: 10, y: 5, width: 100, height: 20)))
            view.addSubview(NSView(frame: CGRect(x: 0, y: 30, width: 50, height: 12)))
            #expect(view.extent == CGSize(width: 110, height: 42))
        }

        @Test("stretched views share the height at the box's width")
        func stretch() {
            let view = element(Log())
            view.stretches = true
            let (first, second) = (NSView(), NSView())
            view.addSubview(first)
            view.addSubview(second)
            view.frame = CGRect(x: 0, y: 0, width: 200, height: 80)
            view.layout()
            #expect(first.frame == CGRect(x: 0, y: 0, width: 200, height: 40))
            #expect(second.frame == CGRect(x: 0, y: 40, width: 200, height: 40))
        }
    }
}
