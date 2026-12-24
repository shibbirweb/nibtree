import AppKit
import NibtreeTokens
import SwiftUI

/// The rich editor's page, or the read-only preview's.
public enum NRichEditorHostVariant: String, CaseIterable, Sendable {
    case editor, preview
}

/// The page a rich Markdown editor is mounted into, in the preview's typography: the Swift side of ui/web
/// `RichEditorHost` (docs/components/RichEditorHost.md). A scrolling document on the editor's background, with a
/// `status` line while it loads and a `notice`, such as why the file is read-only.
///
/// `onready` gets the `NSView` to build an AppKit editor in, once, on the turn of the main queue after it came into a
/// window. It has the document's width and padding; the page is as tall as the views in it, so an editor that grows
/// keeps its own frame as tall as its text. A document that is a SwiftUI view, such as an `NMarkdownView`, is the
/// `content` instead: it brings its own padding, and gets a scroll view only once it does not fit (its state then
/// starts over).
///
/// `onclick` and `onauxclick` (the middle button) get the mouse event of a click in the page, `onkeydown` a key while
/// the page or something in it has the keyboard: true keeps it from the editor and the app. `onscroll` gets how far the
/// page is scrolled. The web's bindable `page` is `.control(_:)`. A `preview` is a tab stop, so keys can scroll it.
public struct NRichEditorHost<Content: View>: View {
    public typealias Variant = NRichEditorHostVariant

    private let label: String
    private let look: NRichEditorHostLook
    private let variant: Variant
    private let handlers: NRichEditorHostHandlers
    private let content: Content
    private var onready: NElementView.Ready?
    private var controller: NRichEditorHostControl?
    /// What it keeps, in one state: SwiftUI pays for each one.
    private struct Kept {
        let core: NRichEditorHostCore
        var overflows: Bool = false
        /// The app asked for the keyboard in a page that had no AppKit view for it.
        var probed: Bool = false
    }

    @State private var kept = Kept(core: NRichEditorHostCore())
    private var core: NRichEditorHostCore { kept.core }
    private var overflows: Bool { get { kept.overflows } nonmutating set { kept.overflows = newValue } }
    private var probed: Bool { get { kept.probed } nonmutating set { kept.probed = newValue } }

    public init(
        label: String, status: String = "", notice: String = "", variant: Variant = .editor,
        onclick: ((NSEvent) -> Void)? = nil, onauxclick: ((NSEvent) -> Void)? = nil,
        onkeydown: ((NSEvent) -> Bool)? = nil, onscroll: ((CGFloat) -> Void)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.label = label
        self.variant = variant
        look = NRichEditorHostLook(status: status, notice: notice)
        handlers = NRichEditorHostHandlers(
            onclick: onclick, onauxclick: onauxclick, onkeydown: onkeydown, onscroll: onscroll)
        self.content = content()
    }

    /// The host with its scrolling and its keyboard focus in `control`.
    public func control(_ control: NRichEditorHostControl) -> Self {
        var host = self
        host.controller = control
        return host
    }

    public var body: some View {
        let look = look
        // An AppKit editor cannot move to a scroll view later, so its page always has one.
        let scrolls = overflows || onready != nil
        core.handlers = handlers
        core.control = controller
        controller?.mount = { [probed = $kept.probed] in probed.wrappedValue = true }
        return NRichEditorHostFrame(
            look: look, overflow: scrolls ? nil : NOptionListOverflow(scrolls: $kept.overflows)
        ) {
            NRichEditorHostFace(look: look, words: !scrolls)
            if scrolls {
                ScrollView(.vertical) {
                    NRichEditorHostPage(look: look) { page(scrolls: true) }
                }
                .scrollBounceBehavior(.basedOnSize)
            } else {
                page(scrolls: false)
            }
        }
        .clipped()
        .modifier(NRichEditorHostKeys(core: core, hears: handlers.onkeydown != nil))
        .layoutValue(key: NStackGrows.self, value: true)
        .layoutValue(key: NStackShrinks.self, value: true)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    /// The page's views: in the host's own layout while they fit, or in the scroll view's page.
    @ViewBuilder
    private func page(scrolls: Bool) -> some View {
        if scrolls {
            NRichEditorHostWords(look: look)
                .layoutValue(key: NRichEditorHostPart.self, value: .words)
        }
        content
        if let onready {
            NElementMount(
                box: NElementHostBox(fill: .none, stretch: false, hidden: false), clip: false, onready: onready
            )
            .layoutValue(key: NRichEditorHostPart.self, value: .element)
        }
        if hasProbe(scrolls: scrolls) {
            NLiveOnly { NRichEditorHostProbe(core: core, isTabStop: variant == .preview, scrolls: scrolls) }
                .layoutValue(key: NRichEditorHostPart.self, value: .probe)
        }
    }

    /// The AppKit view costs more than a short page, so it is there only for what needs it: the app hears clicks or
    /// keys, or asked for the keyboard, or the page scrolls and someone follows or moves it.
    private func hasProbe(scrolls: Bool) -> Bool {
        let follows = handlers.onscroll != nil || controller != nil || variant == .preview
        return handlers.isHeard || probed || (scrolls && follows)
    }
}

extension NRichEditorHost where Content == EmptyView {
    /// The page of an editor the app builds in the view that `onready` gets.
    public init(
        label: String, status: String = "", notice: String = "", variant: Variant = .editor,
        onclick: ((NSEvent) -> Void)? = nil, onauxclick: ((NSEvent) -> Void)? = nil,
        onkeydown: ((NSEvent) -> Bool)? = nil, onscroll: ((CGFloat) -> Void)? = nil,
        onready: @escaping @MainActor (NSView) -> Void
    ) {
        self.init(
            label: label, status: status, notice: notice, variant: variant, onclick: onclick,
            onauxclick: onauxclick, onkeydown: onkeydown, onscroll: onscroll
        ) {
            EmptyView()
        }
        self.onready = { element in
            onready(element)
            return nil
        }
    }
}

/// The web `RichEditorHost`'s `page`: keep one next to the page's state and hand it to `NRichEditorHost.control(_:)`.
@MainActor
public final class NRichEditorHostControl {
    /// The view under the page, once there is one.
    weak var view: NRichEditorHostView?
    /// Makes that view, in a page that has none.
    var mount: (() -> Void)?
    private var wanted: CGFloat?
    private var glides = false
    private var wantsFocus = false

    /// How far the page is scrolled down. It stays as it was once the page is gone, to keep for the next time.
    public internal(set) var top: CGFloat = 0

    public init() {}

    /// How tall the page and the part of it in view are; nil while it does not scroll.
    var room: (page: CGFloat, seen: CGFloat)? { view?.room }

    /// Scrolls the page to `top`, or as near as it goes, once what the app changed in this turn is laid out.
    /// `smooth` glides there, unless the reader asked macOS for less motion.
    public func scroll(to top: CGFloat, smooth: Bool = false) {
        wanted = top
        glides = smooth
        DispatchQueue.main.asyncAfter(deadline: .now() + 1 / 60) { [weak self] in
            MainActor.assumeIsolated { self?.settle() }
        }
    }

    /// Gives the page itself the keyboard, such as while its file is read-only.
    public func focus() {
        wantsFocus = true
        if view == nil {
            mount?()
        }
        settle()
    }

    /// Does what was asked for before there was a view to do it with.
    func settle() {
        guard let view, let window = view.window else {
            return
        }
        if wantsFocus {
            wantsFocus = false
            window.makeFirstResponder(view)
        }
        if let wanted, view.scrolls {
            self.wanted = nil
            view.scroll(to: wanted, smooth: glides)
        }
    }
}
