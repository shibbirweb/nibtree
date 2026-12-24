import AppKit
import NibtreeUI
import SwiftUI

/// The frame alone, as in the web story, with a text view in place of a terminal: type in it, right-click it, and see
/// that it keeps its text through the states and while the screen is hidden.
struct TerminalScreenStory: View {
    @State private var status = NTerminalScreenStatus.starting
    @State private var bell = 0
    @State private var ended = true
    @State private var dropping = false
    @State private var hidden = false
    @State private var last = "Right-click the screen"

    var body: some View {
        NStack(gap: .md) {
            NStack(direction: .row, gap: .md, align: .center) {
                NSegmented(
                    options: [
                        NSegmentedOption(value: NTerminalScreenStatus.ready, label: "Ready"),
                        NSegmentedOption(value: NTerminalScreenStatus.starting, label: "Starting"),
                        NSegmentedOption(value: NTerminalScreenStatus.failed, label: "Failed"),
                    ], value: $status, label: "State")
                NButton("Ring the Bell", size: .small) { bell += 1 }
                NButton("Corner Card", size: .small) { ended.toggle() }
                NButton("Drop Outline", size: .small) { dropping.toggle() }
                NButton(hidden ? "Show" : "Hide", size: .small) { hidden.toggle() }
            }
            NText(last, tone: .dim)
            NTerminalScreen(
                height: .medium, hidden: hidden, status: status,
                message: status == .failed ? "zsh could not start" : "Starting zsh...",
                detail: "No such file or directory", dropTarget: dropping, bell: bell,
                onready: { element in
                    element.addSubview(Self.terminal())
                    return nil
                },
                onretry: { status = .starting },
                oncontextmenu: { _ in last = "Right click" },
                onfocusin: { last = "The terminal has the keyboard" }
            ) {
                if ended {
                    NCornerCard(message: "Agent exited") {
                        NButton("Restart", size: .small) { ended = false }
                    }
                }
            }
        }
        .frame(width: 640)
    }

    private static func terminal() -> NSView {
        let text = NSTextView()
        text.string = "$ git status"
        text.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        text.textColor = .secondaryLabelColor
        text.drawsBackground = false
        return text
    }
}
