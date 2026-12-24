import AppKit
import SwiftUI

/// The screen's background and its terminal, with what its state shows over it: a starting screen's spinner and words,
/// or a failed one's message, detail and Retry button.
struct NTerminalScreenBase: View {
    let look: NTerminalScreenLook
    let hidden: Bool
    let ligatures: Bool
    let onready: NElementView.Ready?
    let onretry: (() -> Void)?
    let still: NTerminalStill?
    /// The detail is drawn until the pointer comes over it (or VoiceOver is on), when it becomes selectable text.
    @State private var live = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    var body: some View {
        terminal
        state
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
}

/// What may lie over a screen: the bell's flash, the drop outline, and the views that hear for the app.
struct NTerminalScreenCovers: View {
    let flashing, dropTarget: Bool
    let oncontextmenu: ((NSEvent) -> Void)?
    let onfocusin: (() -> Void)?

    var body: some View {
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
}
