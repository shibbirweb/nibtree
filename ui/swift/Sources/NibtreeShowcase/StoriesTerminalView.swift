import NibtreeUI
import SwiftUI

/// The web's story. There is no shell: it echoes what is typed, like a line editor, to show the colors and the states.
struct TerminalViewStory: View {
    @State private var status = NTerminalScreenStatus.ready
    @State private var bell = 0
    @State private var isSmall = false
    @State private var size = "80 by 24"
    @State private var terminal: NTerminal?

    private static let prompt = "\u{1B}[32mstorefront\u{1B}[0m \u{1B}[34mmain\u{1B}[0m $ "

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
                NButton("Smaller Text", size: .small) { isSmall.toggle() }
                NButton("Many Lines", size: .small) { writeMany() }
                NText(size, tone: .dim)
            }
            NTerminalView(
                label: "Terminal", height: .medium, status: status,
                message: status == .failed ? "The shell could not start" : "Starting zsh",
                detail: status == .failed ? "zsh: no such file or directory" : "",
                textSize: isSmall ? .codeSmall : .code, bell: bell, onready: { ready($0) }, oninput: { typed($0) },
                onresize: { columns, rows in size = "\(columns) by \(rows)" }, onretry: { status = .ready })
        }
        .frame(width: 640)
    }

    private func ready(_ made: NTerminal) {
        terminal = made
        made.onbell = { bell += 1 }
        made.write("\u{1B}[1mWelcome\u{1B}[0m: colors \u{1B}[31mred \u{1B}[32mgreen \u{1B}[33myellow \u{1B}[34mblue")
        made.write(" \u{1B}[35mmagenta \u{1B}[36mcyan\u{1B}[0m\r\n" + Self.prompt)
    }

    private func typed(_ text: String) {
        switch text {
        case "\r": terminal?.write("\r\n" + Self.prompt)
        case "\u{7F}": terminal?.write("\u{08} \u{08}")
        default: terminal?.write(text)
        }
    }

    private func writeMany() {
        let lines = (1...200).map { "\u{1B}[33m\($0)\u{1B}[0m a line of output" }
        terminal?.write("\r\n" + lines.joined(separator: "\r\n") + "\r\n" + Self.prompt)
    }
}
