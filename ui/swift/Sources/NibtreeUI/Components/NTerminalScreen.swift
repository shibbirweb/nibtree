import AppKit
import NibtreeTokens
import SwiftUI

/// Starting shows a spinner, failed a message over the terminal.
public enum NTerminalScreenStatus: String, CaseIterable, Sendable {
    case starting, ready, failed
}

/// The frame of a terminal: the view the app opens its terminal in, its states, bell flash and drop outline: the Swift
/// side of ui/web `TerminalScreen` (docs/components/TerminalScreen.md). It makes no terminal.
///
/// `onready` gets the `NSView` to put the terminal in, once, on the turn of the main queue after it came into a window,
/// and may return a cleanup, which runs after the screen is gone. It lies inside the screen's padding, and the terminal
/// fills it. It is also the web's bindable `element`. Whether there is an `onready` must not change while the screen
/// shows. `ligatures` reach a terminal that is an `NTerminalSurface`.
///
/// A `hidden` screen keeps its terminal, at its size, and its overlays' state. It takes no room, but a stack around it
/// still keeps a gap for it. Each new `bell` count flashes the screen once; more during a flash are ignored, as binary
/// output can ring thousands of times.
///
/// `oncontextmenu` gets the right click (or Ctrl click) anywhere on the screen, in place of the terminal's own menu.
/// `onfocusin` hears the terminal, or a field over it, take the keyboard. `id` is the accessibility identifier.
/// Overlays such as an `NFloatingFindBar` or an `NCornerCard` are the content; each gets the whole screen as its room.
public struct NTerminalScreen<Content: View>: View {
    private let id: String?
    private let look: NTerminalScreenLook
    private let height: NViewHeight
    private let hidden: Bool
    private let ligatures: Bool
    private let dropTarget: Bool
    private let bell: Int
    private let onready: NElementView.Ready?
    private let onretry: (() -> Void)?
    private let oncontextmenu: ((NSEvent) -> Void)?
    private let onfocusin: (() -> Void)?
    private let content: Content
    /// A terminal that only shows its text, in place of a view of the app.
    private var still: NTerminalStill?

    @State private var flashing = false
    /// The detail is drawn until the pointer comes over it (or VoiceOver is on), when it becomes selectable text.
    @State private var live = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    public init(
        id: String? = nil, height: NViewHeight = .fill, hidden: Bool = false,
        status: NTerminalScreenStatus = .ready, message: String = "", detail: String = "", ligatures: Bool = false,
        dropTarget: Bool = false, bell: Int = 0,
        onready: (@MainActor (NSView) -> (@MainActor () -> Void)?)? = nil, onretry: (() -> Void)? = nil,
        oncontextmenu: ((NSEvent) -> Void)? = nil, onfocusin: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.id = id
        look = NTerminalScreenLook(status: status, message: message, detail: detail)
        self.height = height
        self.hidden = hidden
        self.ligatures = ligatures
        self.dropTarget = dropTarget
        self.bell = bell
        self.onready = onready
        self.onretry = onretry
        self.oncontextmenu = oncontextmenu
        self.onfocusin = onfocusin
        self.content = content()
    }

    public var body: some View {
        let grows = height.points == nil && !hidden
        NTerminalScreenLayout(look: look, height: height.points, hidden: hidden) {
            terminal
            state
            content
            if flashing {
                NTerminalScreenFlash()
            }
            if dropTarget {
                NTerminalScreenDrop()
            }
            if let oncontextmenu {
                NDiffFrameMenu(oncontextmenu: oncontextmenu)
            }
            if let onfocusin {
                NTerminalScreenFocus(onfocusin: onfocusin)
            }
        }
        .clipped()
        // Not a branch: hiding must not make the terminal or the overlays' state anew.
        .opacity(hidden ? 0 : 1)
        .allowsHitTesting(!hidden)
        .onChange(of: bell) { ring() }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(id ?? "")
        .accessibilityHidden(hidden)
        .layoutValue(key: NStackGrows.self, value: grows)
        .layoutValue(key: NStackShrinks.self, value: grows)
        .layoutValue(key: NStackAlignSelf.self, value: .stretch)
    }

    /// The background and the terminal, with the state's words over it, or in the background's canvas without one.
    @ViewBuilder private var terminal: some View {
        if let onready {
            NTerminalScreenFace(look: look, words: false)
            NTerminalScreenMount(
                ligatures: ligatures, hidden: hidden, covered: look.status == .failed, onready: onready
            )
            .layoutValue(key: NTerminalScreenPart.self, value: .element)
            if look.status != .ready {
                words(fills: look.status == .failed)
            }
        } else if let still, look.status != .failed {
            NTerminalScreenFace(look: look, words: false)
            still.layoutValue(key: NTerminalScreenPart.self, value: .element)
            if look.status == .starting {
                words(fills: false)
            }
        } else {
            words(fills: true)
        }
    }

    func showing(_ still: NTerminalStill?) -> Self {
        var screen = self
        screen.still = still
        return screen
    }

    private func words(fills: Bool) -> some View {
        NTerminalScreenFace(look: look, fills: fills, showsDetail: !selectsDetail)
            .onHover { inside in
                if inside && !live && look.detail != nil {
                    live = true
                }
            }
            // A starting screen's words are for the eye: the pointer is the terminal's.
            .allowsHitTesting(look.status == .failed)
    }

    private var selectsDetail: Bool { live || voiceOver }

    @ViewBuilder private var state: some View {
        switch look.status {
        case .ready:
            EmptyView()
        case .starting:
            // The spinner is the status region and reads the message.
            NSpinner(label: look.message?.text ?? "Starting", size: .small)
                .allowsHitTesting(false)
                .layoutValue(key: NTerminalScreenPart.self, value: .spinner)
        case .failed:
            if selectsDetail, let detail = look.detail {
                NTerminalScreenDetail(spec: detail)
                    .layoutValue(key: NTerminalScreenPart.self, value: .detail)
            }
            if let onretry {
                NButton("Retry", size: .small, action: onretry)
                    .layoutValue(key: NTerminalScreenPart.self, value: .retry)
            }
        }
    }

    private func ring() {
        guard !flashing else {
            return
        }
        flashing = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(GMMotion.flash))
            flashing = false
        }
    }
}

extension NTerminalScreen where Content == EmptyView {
    /// A screen with nothing over the terminal.
    public init(
        id: String? = nil, height: NViewHeight = .fill, hidden: Bool = false,
        status: NTerminalScreenStatus = .ready, message: String = "", detail: String = "", ligatures: Bool = false,
        dropTarget: Bool = false, bell: Int = 0,
        onready: (@MainActor (NSView) -> (@MainActor () -> Void)?)? = nil, onretry: (() -> Void)? = nil,
        oncontextmenu: ((NSEvent) -> Void)? = nil, onfocusin: (() -> Void)? = nil
    ) {
        self.init(
            id: id, height: height, hidden: hidden, status: status, message: message, detail: detail,
            ligatures: ligatures, dropTarget: dropTarget, bell: bell, onready: onready, onretry: onretry,
            oncontextmenu: oncontextmenu, onfocusin: onfocusin
        ) {
            EmptyView()
        }
    }
}
