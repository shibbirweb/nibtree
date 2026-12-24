import AppKit
import NibtreeTokens
import SwiftUI

/// The font size of a terminal: 13 or 12.5 points.
public enum NTerminalTextSize: String, CaseIterable, Sendable {
    case code, codeSmall

    var points: CGFloat {
        switch self {
        case .code: GMFontSize.code
        case .codeSmall: GMFontSize.codeSmall
        }
    }
}

/// A terminal screen in the theme's terminal colors, with starting and failed states: the Swift side of ui/web
/// `TerminalView` (docs/components/TerminalView.md), with a terminal of its own in place of xterm.js. It runs no shell:
/// write output to the `NTerminal` that `onready` gets, send `oninput` to the shell and `onresize` to its size.
///
/// `onready` is called once, on the turn of the main queue after the view came into a window; `onresize` before it when
/// the grid is not 80 by 24. Overlays such as an `NFloatingFindBar` are the content. A user's font size goes to the
/// terminal's `fontSize`.
///
/// `.terminal(_:)` shows a terminal the app made, which outlives the view. Without `onready`, `oninput` and `onresize`
/// nobody can type in it: the view only draws its text. Whether there are any must not change while the view shows, nor
/// may the terminal.
public struct NTerminalView<Content: View>: View {
    private let label: String
    private let height: NViewHeight
    private let status: NTerminalScreenStatus
    private let message: String
    private let detail: String
    private let textSize: NTerminalTextSize
    private let ligatures: Bool
    private let dropTarget: Bool
    private let bell: Int
    private let onready: ((NTerminal) -> Void)?
    private let oninput: ((String) -> Void)?
    private let onresize: ((_ columns: Int, _ rows: Int) -> Void)?
    private let onretry: (() -> Void)?
    private let content: Content
    private var given: NTerminal?

    @State private var box = NTerminalBox()
    @Environment(\.nibtreePalette) private var palette

    public init(
        label: String, height: NViewHeight = .fill, status: NTerminalScreenStatus = .ready, message: String = "",
        detail: String = "", textSize: NTerminalTextSize = .code, ligatures: Bool = false, dropTarget: Bool = false,
        bell: Int = 0, onready: ((NTerminal) -> Void)? = nil, oninput: ((String) -> Void)? = nil,
        onresize: ((_ columns: Int, _ rows: Int) -> Void)? = nil, onretry: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.label = label
        self.height = height
        self.status = status
        self.message = message
        self.detail = detail
        self.textSize = textSize
        self.ligatures = ligatures
        self.dropTarget = dropTarget
        self.bell = bell
        self.onready = onready
        self.oninput = oninput
        self.onresize = onresize
        self.onretry = onretry
        self.content = content()
    }

    /// Shows a terminal the app made.
    public func terminal(_ terminal: NTerminal) -> Self {
        var view = self
        view.given = terminal
        return view
    }

    public var body: some View {
        let terminal = given ?? box.terminal
        if onready != nil || oninput != nil || onresize != nil {
            let _ = hear(terminal)
            screen(onready: { element in open(terminal, in: element) })
                .onChange(of: palette) { box.surface?.palette = palette }
                .onChange(of: textSize) { box.surface?.textSize = textSize }
                .onChange(of: label) { box.surface?.setAccessibilityLabel(label) }
        } else {
            screen(onready: nil)
                .showing(NTerminalStill(terminal: terminal, label: label, textSize: textSize, ligatures: ligatures))
        }
    }

    private func screen(
        onready: (@MainActor (NSView) -> (@MainActor () -> Void)?)?
    ) -> NTerminalScreen<Content> {
        NTerminalScreen(
            height: height, status: status, message: message, detail: detail, ligatures: ligatures,
            dropTarget: dropTarget, bell: bell, onready: onready, onretry: onretry
        ) {
            content
        }
    }

    /// The handlers of this body, which may hold newer state than the last one's.
    private func hear(_ terminal: NTerminal) {
        terminal.oninput = oninput
        terminal.onresize = onresize
    }

    private func open(_ terminal: NTerminal, in element: NSView) -> (@MainActor () -> Void)? {
        let surface = NTerminalSurfaceView(terminal: terminal, palette: palette, textSize: textSize)
        surface.setAccessibilityLabel(label)
        surface.frame = element.bounds
        element.addSubview(surface)
        box.surface = surface
        // The last view of this terminal may have let go of them.
        hear(terminal)
        surface.fit()
        terminal.tellSize()
        onready?(terminal)
        return { surface.close() }
    }
}

extension NTerminalView where Content == EmptyView {
    /// A terminal with nothing over it.
    public init(
        label: String, height: NViewHeight = .fill, status: NTerminalScreenStatus = .ready, message: String = "",
        detail: String = "", textSize: NTerminalTextSize = .code, ligatures: Bool = false, dropTarget: Bool = false,
        bell: Int = 0, onready: ((NTerminal) -> Void)? = nil, oninput: ((String) -> Void)? = nil,
        onresize: ((_ columns: Int, _ rows: Int) -> Void)? = nil, onretry: (() -> Void)? = nil
    ) {
        self.init(
            label: label, height: height, status: status, message: message, detail: detail, textSize: textSize,
            ligatures: ligatures, dropTarget: dropTarget, bell: bell, onready: onready, oninput: oninput,
            onresize: onresize, onretry: onretry
        ) {
            EmptyView()
        }
    }
}

/// What a terminal view keeps between its bodies: its own terminal, made only when it needs one.
@MainActor
final class NTerminalBox {
    private(set) lazy var terminal = NTerminal()
    weak var surface: NTerminalSurfaceView?
}
