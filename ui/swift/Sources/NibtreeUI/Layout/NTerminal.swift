import AppKit
import Observation

/// The terminal of an `NTerminalView`: what `onready` hands to the app, in the place of the web's xterm `Terminal`. It
/// runs no shell. Write a shell's output to it; the view's `oninput` hears what to send back.
///
/// An app that keeps its terminals makes them itself and gives each to a view with `.terminal(_:)`. One is shown by one
/// view at a time and keeps its text while none shows it.
@MainActor
@Observable
public final class NTerminal {
    /// Grows with every change a canvas has to draw.
    private(set) var version = 0

    @ObservationIgnored private(set) var core: NTerminalCore
    @ObservationIgnored var selection: NTerminalSelection?
    @ObservationIgnored var palette = Palette.light
    @ObservationIgnored weak var surface: NTerminalSurfaceView?
    @ObservationIgnored var oninput: ((String) -> Void)?
    @ObservationIgnored var onresize: ((Int, Int) -> Void)?
    /// The line at the top while the user looks at earlier output; nil follows the output.
    @ObservationIgnored private var held: Int?
    @ObservationIgnored private var told = (columns: NTerminalCore.columns, rows: NTerminalCore.rows)

    /// Each bell the program rings. Count them into the view's `bell` to flash the screen.
    @ObservationIgnored public var onbell: (() -> Void)?
    /// The program named itself.
    @ObservationIgnored public var ontitle: ((String) -> Void)?
    /// Every key first; true keeps it from the terminal, for the app's own shortcuts.
    @ObservationIgnored public var onkey: ((NSEvent) -> Bool)?
    /// A user's font size setting, in place of the view's `textSize`.
    public var fontSize: CGFloat? {
        didSet {
            version &+= 1
            surface?.refit()
        }
    }

    /// `scrollback` is how many lines to keep above the screen.
    public init(scrollback: Int = 1000) {
        core = NTerminalCore(scrollback: max(0, scrollback))
    }

    public var columns: Int { core.grid.columns }
    public var rows: Int { core.grid.rows }
    /// All of its text, scrolled lines too.
    public var text: String { core.text }

    // MARK: Output

    public func write(_ text: String) {
        write(text.utf8)
    }

    /// Output as it comes from a shell: a character or a command may be cut in two.
    public func write(_ bytes: some Sequence<UInt8>) {
        core.feed(bytes)
        settle()
    }

    /// Empties the terminal but for the line of the cursor.
    public func clear() {
        core.clear()
        selection = nil
        held = nil
        changed()
    }

    /// Back to an empty terminal, without the program's modes.
    public func reset() {
        core.reset()
        selection = nil
        held = nil
        changed()
    }

    /// Passes on what the program did besides writing.
    private func settle() {
        for kind in core.asked {
            answer(kind)
        }
        let (replies, bells, title) = (core.replies, core.bells, core.title)
        core.asked = []
        core.replies = ""
        core.bells = 0
        core.title = nil
        changed()
        if !replies.isEmpty {
            oninput?(replies)
        }
        for _ in 0..<bells {
            onbell?()
        }
        if let title {
            ontitle?(title)
        }
    }

    /// The text, background or cursor color, as X11 writes colors.
    private func answer(_ kind: Int) {
        let color = palette.cgColor(kind == 10 ? .termForeground : kind == 11 ? .termBackground : .termCursor)
        let parts = (color.components ?? []).prefix(3).map { part in
            let byte = String(Int((part * 255).rounded()), radix: 16)
            let padded = byte.count == 1 ? "0" + byte : byte
            return padded + padded
        }
        core.replies += "\u{1B}]\(kind);rgb:\(parts.joined(separator: "/"))\u{1B}\\"
    }

    private func changed() {
        version &+= 1
        surface?.changed()
    }

    // MARK: Input

    /// Sends text as if it was typed: the view shows the cursor again and drops the selection.
    public func input(_ text: String) {
        guard !text.isEmpty else {
            return
        }
        if held != nil || selection != nil {
            held = nil
            selection = nil
            changed()
        }
        oninput?(text)
    }

    /// Sends text as a paste, which programs can tell from typing.
    public func paste(_ text: String) {
        let end = "\u{1B}[201~"
        let lines = text.replacingOccurrences(of: "\r\n", with: "\r").replacingOccurrences(of: "\n", with: "\r")
        guard core.modes.bracketedPaste else {
            input(lines)
            return
        }
        // Text that ends the paste itself could run a command.
        input("\u{1B}[200~" + lines.replacingOccurrences(of: end, with: "") + end)
    }

    /// Gives the terminal the keyboard.
    public func focus() {
        if let surface {
            surface.window?.makeFirstResponder(surface)
        }
    }

    // MARK: Selection

    public var selectedText: String { selection.map { core.words(of: $0) } ?? "" }

    public func selectAll() {
        let first = core.grid.dropped
        let last = max(0, (core.grid.lines.lastIndex { $0.length > 0 }) ?? 0)
        select(
            NTerminalSelection(
                anchor: NTerminalSpot(line: first, column: 0),
                head: NTerminalSpot(line: first + last, column: core.grid.columns)))
    }

    func select(_ next: NTerminalSelection?) {
        if next != selection {
            selection = next
            changed()
        }
    }

    // MARK: Scrolling

    /// The first line in view.
    var first: Int {
        held.map { min(max($0 - core.grid.dropped, 0), core.grid.base) } ?? core.grid.base
    }

    /// Down by `lines`, or up when it is less than 0.
    public func scroll(by lines: Int) {
        scroll(to: first + lines)
    }

    public func scrollToBottom() {
        scroll(to: core.grid.base)
    }

    func scroll(to line: Int) {
        let before = first
        held = line >= core.grid.base ? nil : max(0, line) + core.grid.dropped
        if first != before {
            changed()
        }
    }

    // MARK: Size

    /// Makes the grid fill `room`. Draws nothing and tells nobody: it may run while a view draws.
    func fit(_ room: CGSize, metrics: NTerminalMetrics) {
        guard room.width > 0, room.height > 0 else {
            return
        }
        let grid = NTerminalPlan.grid(in: room, advance: metrics.advance, cellHeight: metrics.cellHeight)
        guard grid.columns != columns || grid.rows != rows else {
            return
        }
        if grid.columns != columns {
            // The lines wrap anew, so the places in them are gone.
            selection = nil
        }
        core.resize(columns: grid.columns, rows: grid.rows)
    }

    /// Calls `onresize` when the grid has another size than the shell knows.
    func tellSize() {
        guard told.columns != columns || told.rows != rows else {
            return
        }
        told = (columns, rows)
        onresize?(columns, rows)
    }
}
