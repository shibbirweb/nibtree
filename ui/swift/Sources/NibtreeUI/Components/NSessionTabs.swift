import AppKit
import NibtreeTokens
import SwiftUI

/// A running session: its name, the icon of its state in the state's color (`tone`, dim by default) and its tooltip
/// (the name by default).
public struct NSession: Sendable {
    public let key: String
    public let name: String
    public let icon: GMIconName
    public let tone: NEditorTabIconTone?
    public let title: String?

    public init(key: String, name: String, icon: GMIconName, tone: NEditorTabIconTone? = nil, title: String? = nil) {
        self.key = key
        self.name = name
        self.icon = icon
        self.tone = tone
        self.title = title
    }
}

/// A strip of running sessions, such as Run's script runs: the Swift side of ui/web `SessionTabs`
/// (docs/components/SessionTabs.md). The selected session is underlined in the accent. `onClose` shows a close button
/// on it and on the one under the pointer. `onContextMenu` gets the spot in the window where its `NMenu` opens.
///
/// One canvas draws every session. A strip too narrow for them scrolls sideways with the wheel or a trackpad.
public struct NSessionTabs: View {
    private let sessions: [NSession]
    @Binding private var value: String?
    private let label: String
    private let onSelect: ((String) -> Void)?
    private let onClose: ((String) -> Void)?
    private let onContextMenu: ((String, CGPoint) -> Void)?
    private let look: NSessionTabsLook
    @State private var core = NTabStripCore()
    @State private var hovered: NSessionTabsPlan.Hit?
    /// How far the strip was scrolled last, so that scrolling draws it again.
    @State private var scrolled: CGFloat = 0

    public init(
        sessions: [NSession], value: Binding<String?> = .constant(nil), label: String,
        onSelect: ((String) -> Void)? = nil, onClose: ((String) -> Void)? = nil,
        onContextMenu: ((String, CGPoint) -> Void)? = nil
    ) {
        self.sessions = sessions
        _value = value
        self.label = label
        self.onSelect = onSelect
        self.onClose = onClose
        self.onContextMenu = onContextMenu
        look = NSessionTabsLook(sessions: sessions, value: value.wrappedValue, closable: onClose != nil)
    }

    public var body: some View {
        if core.isListening {
            core.listen { event in passes(event) }
        }
        return strip
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let spot):
                    core.spot = spot
                    core.listen { event in passes(event) }
                    point(at: look.plan.hit(at: core.inContent(spot)))
                case .ended:
                    core.stopListening()
                    point(at: nil)
                }
            }
            .onTapGesture(coordinateSpace: .local) { spot in press(at: spot) }
            .onDisappear {
                core.stopListening()
                point(at: nil)
            }
            .accessibilityRepresentation { spoken }
    }

    private var strip: some View {
        let (look, core, hot, scrolled) = (look, core, hovered, scrolled)
        return NSessionTabsFrame(look: look, core: core, keys: sessions.map(\.key)) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    // The layout may have scrolled back since, in a strip that got wider or lost a session.
                    let offset = min(scrolled, core.offset)
                    context.withCGContext { cg in
                        look.draw(hovered: hot, offset: offset, size: size, palette: palette, scale: scale, in: cg)
                    }
                }
            }
        }
    }

    /// The sessions as VoiceOver reads them: a button each, and its close button.
    private var spoken: some View {
        HStack {
            ForEach(sessions, id: \.key) { session in
                Button(session.name) { select(session.key) }
                    .accessibilityAddTraits(session.key == value ? .isSelected : [])
                if let onClose {
                    Button("Close \(session.name)") { onClose(session.key) }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private func select(_ key: String) {
        value = key
        onSelect?(key)
    }

    private func press(at spot: CGPoint) {
        guard let hit = look.plan.hit(at: core.inContent(spot)), sessions.indices.contains(hit.index) else {
            return
        }
        let key = sessions[hit.index].key
        if hit.close {
            onClose?(key)
        } else {
            select(key)
        }
    }

    /// The pointer came to a session or its close button, or left them: its color and tooltip.
    private func point(at hit: NSessionTabsPlan.Hit?) {
        guard hit != hovered else {
            return
        }
        if let old = hovered.flatMap({ tooltip($0) }) {
            NHoverHelpHost.hide(old)
        }
        hovered = hit
        if let new = hit.flatMap({ tooltip($0) }) {
            NHoverHelpHost.show(new)
        }
    }

    private func tooltip(_ hit: NSessionTabsPlan.Hit) -> String? {
        guard sessions.indices.contains(hit.index) else {
            return nil
        }
        let session = sessions[hit.index]
        return hit.close ? "Close" : session.title ?? session.name
    }

    /// Whether an event goes on to the app, after the strip used it: the wheel scrolls it, a right click tells the app.
    private func passes(_ event: NSEvent) -> Bool {
        switch event.type {
        case .scrollWheel:
            let step = NTabDrag.wheelStep(
                deltaX: event.scrollingDeltaX, deltaY: event.scrollingDeltaY, exact: event.hasPreciseScrollingDeltas,
                held: !event.modifierFlags.isDisjoint(with: [.command, .control]))
            guard step != 0, core.scroll(by: step) else {
                return true
            }
            scrolled = core.offset
            point(at: look.plan.hit(at: core.inContent(core.spot)))
            return false
        case .rightMouseDown:
            return !openMenu(event)
        case .leftMouseDown:
            return !(event.modifierFlags.contains(.control) && openMenu(event))
        default:
            return true
        }
    }

    /// Tells the app of a right click on a session; returns whether there was one to tell.
    private func openMenu(_ event: NSEvent) -> Bool {
        guard let onContextMenu, let hit = look.plan.hit(at: core.inContent(core.spot)),
            sessions.indices.contains(hit.index), let window = event.window,
            let spot = NPopoverWatch.spot(event.locationInWindow, in: window)
        else {
            return false
        }
        onContextMenu(sessions[hit.index].key, spot)
        return true
    }
}
