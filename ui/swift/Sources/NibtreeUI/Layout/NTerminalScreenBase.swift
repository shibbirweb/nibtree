import AppKit
import SwiftUI

/// The screen's background and its terminal, with what its state shows over it.
struct NTerminalScreenBase: View {
    let look: NTerminalScreenLook
    let hidden: Bool
    let ligatures: Bool
    let onready: NElementView.Ready?
    let onretry: (() -> Void)?
    let still: NTerminalStill?

    /// The background and the terminal, with the state's words over it, or in the background's canvas without one.
    var body: some View {
        if let onready {
            NTerminalScreenFace(look: look, words: false)
            NTerminalScreenMount(
                ligatures: ligatures, hidden: hidden, covered: look.status == .failed, onready: onready
            )
            .layoutValue(key: NTerminalScreenPart.self, value: .element)
            if look.status != .ready {
                NTerminalScreenState(look: look, fills: look.status == .failed, onretry: onretry)
            }
        } else if let still, look.status != .failed {
            NTerminalScreenFace(look: look, words: false)
            still.layoutValue(key: NTerminalScreenPart.self, value: .element)
            if look.status == .starting {
                NTerminalScreenState(look: look, fills: false, onretry: nil)
            }
        } else {
            NTerminalScreenState(look: look, fills: true, onretry: onretry)
        }
    }
}

/// A starting screen's spinner and words, or a failed one's message, detail and Retry button; `fills` draws the
/// background under them.
struct NTerminalScreenState: View {
    let look: NTerminalScreenLook
    let fills: Bool
    let onretry: (() -> Void)?

    var body: some View {
        if look.status == .starting {
            // The words are for the eye: the pointer is the terminal's. The spinner is the status region and reads the
            // message.
            NTerminalScreenFace(look: look, fills: fills)
                .allowsHitTesting(false)
            NSpinner(label: look.message?.text ?? "Starting", size: .small)
                .allowsHitTesting(false)
                .layoutValue(key: NTerminalScreenPart.self, value: .spinner)
        } else {
            if let detail = look.detail {
                NTerminalScreenFailed(look: look, detail: detail, fills: fills)
            } else {
                NTerminalScreenFace(look: look, fills: fills)
            }
            if let onretry {
                NButton("Retry", size: .small, action: onretry)
                    .layoutValue(key: NTerminalScreenPart.self, value: .retry)
            }
        }
    }
}

/// A failed screen's words with a detail, which is drawn until the pointer comes over it (or VoiceOver is on), when it
/// becomes selectable text.
private struct NTerminalScreenFailed: View {
    let look: NTerminalScreenLook
    let detail: NTextSpec
    let fills: Bool
    @State private var live = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    var body: some View {
        let selects = live || voiceOver
        NTerminalScreenFace(look: look, fills: fills, showsDetail: !selects)
            .onHover { inside in
                if inside && !live {
                    live = true
                }
            }
        if selects {
            NTerminalScreenDetail(spec: detail)
                .layoutValue(key: NTerminalScreenPart.self, value: .detail)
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
