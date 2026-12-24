import AppKit
import NibtreeTokens
import SwiftUI

/// How a host takes its room: its content's height, a growing child's share of a stack, or all of the host it sits in.
public enum NElementHostFill: String, CaseIterable, Sendable {
    case none, grow, cover
}

/// What a host paints behind its content.
public enum NElementHostSurface: String, CaseIterable, Sendable {
    case none, editor
}

/// A box whose element the app fills itself, such as a terminal that moves between places: the Swift side of ui/web
/// `ElementHost` (docs/components/ElementHost.md). Only for AppKit views the app builds or moves on its own; everything
/// else on a screen is library components.
///
/// `onready` gets the box's `NSView` once, on the turn of the main queue after it came into a window, and may return a
/// cleanup, which runs after the host is gone. The element is as big as the box and lies behind `content`. The app adds
/// its views to it and places them (frames, autoresizing or constraints), or lets `stretch` do it: then the mounted
/// views, and the content's, share the height. Without a `fill`, the box is as high as its content or as the lowest
/// edge of the mounted views.
///
/// `cover` fills the `NElementHost` it sits in and takes no room there; anywhere else it takes the room on offer.
/// A `hidden` host keeps its element, its views and its content's state, and takes no room, but a stack around it
/// still keeps a gap for it. Changing `clip`, `fill` or whether there is a `label` makes the element anew, so keep
/// those fixed while a view is mounted.
public struct NElementHost<Content: View>: View {
    private let label: String?
    private let surface: NElementHostSurface
    private let clip: Bool
    private let box: NElementHostBox
    private let onready: NElementView.Ready?
    private let content: Content

    public init(
        label: String? = nil, fill: NElementHostFill = .none, surface: NElementHostSurface = .none,
        hidden: Bool = false, clip: Bool = false, stretch: Bool = false,
        onready: (@MainActor (NSView) -> (@MainActor () -> Void)?)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.label = label
        self.surface = surface
        self.clip = clip
        box = NElementHostBox(fill: fill, stretch: stretch, hidden: hidden)
        self.onready = onready
        self.content = content()
    }

    public var body: some View {
        NElementHostLayout(box: box) {
            if surface == .editor {
                Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                    MainActor.assumeIsolated {
                        let palette = context.environment.nibtreePalette
                        context.withCGContext { cg in
                            cg.setFillColor(palette.cgColor(.editorBg))
                            cg.fill(CGRect(origin: .zero, size: size))
                        }
                    }
                }
                .layoutValue(key: NElementHostPartKey.self, value: .surface)
            }
            if let onready {
                NElementMount(box: box, clip: clip, onready: onready)
                    .layoutValue(key: NElementHostPartKey.self, value: .element)
            }
            content
        }
        // Not a branch: hiding must not make the element or the content's state anew.
        .opacity(box.hidden ? 0 : 1)
        .modifier(NElementHostChrome(clip: clip, label: label))
        .layoutValue(key: NStackGrows.self, value: box.grows)
        .layoutValue(key: NStackShrinks.self, value: box.grows)
        .layoutValue(key: NElementHostPartKey.self, value: box.part)
    }
}

extension NElementHost where Content == EmptyView {
    /// A host with nothing inside but what the app mounts.
    public init(
        label: String? = nil, fill: NElementHostFill = .none, surface: NElementHostSurface = .none,
        hidden: Bool = false, clip: Bool = false, stretch: Bool = false,
        onready: (@MainActor (NSView) -> (@MainActor () -> Void)?)? = nil
    ) {
        self.init(
            label: label, fill: fill, surface: surface, hidden: hidden, clip: clip, stretch: stretch, onready: onready
        ) {
            EmptyView()
        }
    }
}
