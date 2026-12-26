import AppKit
import NibtreeTokens
import SwiftUI

/// A modal dialog over a dimmed window: a title, the content and the actions on the right: the Swift side of ui/web
/// `Dialog` (docs/components/Dialog.md). Put it in an overlay of the window's content: like the web's `position: fixed`
/// layer it takes the whole room, and clicks stay on it. It shows while `open` is true.
///
/// Escape and a click on the dim area close it unless `dismissible` is false; `onclose` hears that first and returns
/// false to keep it open. Cmd+Return (Ctrl+Return) runs `onsubmit`, and with `enterSubmits` a plain Return in a
/// one-line field does too. These keys work wherever the keyboard is, while nothing is open over the dialog. It takes
/// the keyboard when it opens and gives it back when it goes. A view's children sit in a row, the others' in a
/// column. The body scrolls once it does not fit; it starts over at that moment. `movable` works on the plain title and
/// on `contentTitle`, as on the web: a head with an icon, a subtitle or a close button does not move the dialog.
public struct NDialog<Content: View, Toolbar: View, Sidebar: View, Footnote: View, Actions: View>: View {
    private let open: Binding<Bool>, title: String
    private let variant: NDialogVariant
    private let subtitle: String
    private let icon: GMIconName?
    private let iconTone: NDialogHeadIconTone
    private let width: NDialogWidth?
    private let dismissible: Bool
    private let urgent: Bool
    private let movable: Bool
    private let contentTitle: String
    private let enterSubmits: Bool
    private let onclose: (() -> Bool)?
    private let onsubmit: (() -> Void)?
    var returnSubmits = false
    private let content: () -> Content
    private let toolbar: () -> Toolbar
    private let sidebar: () -> Sidebar
    private let footnote: () -> Footnote
    private let actions: () -> Actions
    /// What it keeps, in one state: SwiftUI pays for each one.
    private struct Kept {
        let watch: NDialogWatch
        var scrolls: Bool = false
        /// How far it was moved from its centered place; kept while it is closed, as on the web.
        var offset: CGSize = CGSize.zero
        var move: NDialogMove?
    }

    @State private var kept = Kept(watch: NDialogWatch())
    private var watch: NDialogWatch { kept.watch }
    private var scrolls: Bool { get { kept.scrolls } nonmutating set { kept.scrolls = newValue } }
    private var offset: CGSize { get { kept.offset } nonmutating set { kept.offset = newValue } }
    private var move: NDialogMove? { get { kept.move } nonmutating set { kept.move = newValue } }
    @FocusState private var focused: Bool
    @Environment(\.nibtreePalette) private var palette
    @Environment(\.displayScale) private var displayScale

    public init(
        open: Binding<Bool>, title: String, variant: NDialogVariant = .message, subtitle: String = "",
        icon: GMIconName? = nil, iconTone: NDialogHeadIconTone = .accent, width: NDialogWidth? = nil,
        dismissible: Bool = true, urgent: Bool = false, movable: Bool = false, contentTitle: String = "",
        enterSubmits: Bool = false, onclose: (() -> Bool)? = nil, onsubmit: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content,
        @ViewBuilder toolbar: @escaping () -> Toolbar = { EmptyView() },
        @ViewBuilder sidebar: @escaping () -> Sidebar = { EmptyView() },
        @ViewBuilder footnote: @escaping () -> Footnote = { EmptyView() },
        @ViewBuilder actions: @escaping () -> Actions = { EmptyView() }
    ) {
        self.open = open
        self.title = title
        self.variant = variant
        (self.subtitle, self.icon, self.iconTone) = (subtitle, icon, iconTone)
        self.width = width
        self.dismissible = dismissible
        self.urgent = urgent
        self.movable = movable
        self.contentTitle = contentTitle
        self.enterSubmits = enterSubmits
        self.onclose = onclose
        self.onsubmit = onsubmit
        self.content = content
        self.toolbar = toolbar
        self.sidebar = sidebar
        self.footnote = footnote
        self.actions = actions
    }

    public var body: some View {
        if open.wrappedValue {
            layer(NDialogLook(title: title, variant: variant, width: width, urgent: urgent))
        }
    }

    /// Asks the owner first, and hides it only when the owner did not say no and has not closed it already (the owner
    /// may show its next question in the same dialog).
    private func close() {
        if let onclose, !onclose() {
            return
        }
        if open.wrappedValue {
            open.wrappedValue = false
        }
    }

    private func listen() {
        watch.urgent = urgent
        watch.options = NDialogKey.Options(
            dismissible: dismissible, canSubmit: onsubmit != nil, enterSubmits: enterSubmits,
            returnSubmits: returnSubmits)
        watch.onAction = { action in
            switch action {
            case .close: close()
            case .submit: onsubmit?()
            }
        }
    }

    private func layer(_ look: NDialogLook) -> some View {
        if watch.isRunning {
            // The callbacks of this update, not of the one the dialog opened with.
            listen()
        }
        let shadow = move == nil ? GMShadows.popup : GMShadows.lifted
        let flow = NDialogFlow(look: look, drawsTitle: drawsTitle && !look.fixed, scrolls: scrolls)
        return NDialogRoom(
            flow: flow, watch: watch, offset: offset, scale: max(1, displayScale), reach: NDialogFace.reach(shadow),
            overflow: overflow
        ) {
            palette.color(.overlay)
                .contentShape(Rectangle())
                .onTapGesture {
                    if dismissible {
                        close()
                    }
                }
                .accessibilityHidden(true)
                .layoutValue(key: NDialogPart.self, value: .backdrop)
            NDialogFace(look: look, drawsTitle: drawsTitle, shadow: shadow, placed: watch.placed)
                // Clicks on the dialog's own background stay on it.
                .contentShape(Rectangle().inset(by: NDialogFace.reach(shadow)))
                .onTapGesture {}
                .layoutValue(key: NDialogPart.self, value: .face)
            inside(look, flow: flow)
        }
        .environment(\.nibtreeCurrentColor, .text)
        .focused($focused)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isModal)
        .modifier(NLayerWindow { opened(in: $0, level: look.layer) })
        .zIndex(look.layer)
        .onAppear { watch.isShown = true }
        .onDisappear {
            watch.isShown = false
            if watch.isRunning {
                watch.stop()
                watch.giveBackSoon()
            }
            move = nil
            scrolls = false
        }
    }

    private func opened(in window: NSWindow, level: Double) {
        if watch.isShown {
            watch.start(in: window, level: level)
            listen()
            focused = true
        }
    }

    /// Hears when the body does not fit, until it scrolls.
    private var overflow: NOptionListOverflow? { scrolls ? nil : NOptionListOverflow(scrolls: $kept.scrolls) }

    /// Whether a head draws the title, with an icon, a subtitle or a close button.
    private var hasHead: Bool {
        variant != .split && (icon != nil || !subtitle.isEmpty || variant == .panel || variant == .view)
    }

    /// The canvas draws a plain title; one that moves the dialog is a view of its own.
    private var drawsTitle: Bool { !hasHead && !movable }

    /// The dialog's own views, straight in the room's layout.
    @ViewBuilder
    private func inside(_ look: NDialogLook, flow: NDialogFlow) -> some View {
        // A question or a small form, as most are, has only what it always has: one choice, not one in the other.
        if drawsTitle, !scrolls, variant == .message || variant == .form {
            toolbar().layoutValue(key: NDialogPart.self, value: .toolbar)
            content().layoutValue(key: NDialogPart.self, value: .body)
            footnote().layoutValue(key: NDialogPart.self, value: .footnote)
            actions().layoutValue(key: NDialogPart.self, value: .actions)
        } else {
            others(look, flow: flow)
        }
    }

    /// Every other dialog's views, some in a layout that cuts them off at the round corners.
    @ViewBuilder
    private func others(_ look: NDialogLook, flow: NDialogFlow) -> some View {
        switch variant {
        case .split:
            NDialogSplit(look: look, drawsTitle: drawsTitle, placed: watch.placed) {
                heading(look)
                sidebar().layoutValue(key: NDialogPart.self, value: .sidebar)
                if !contentTitle.isEmpty {
                    handle(
                        NDialogHead(
                            title: contentTitle, size: .content, onClose: dismissible ? { close() } : nil)
                    )
                    .layoutValue(key: NDialogPart.self, value: .head)
                }
                content().layoutValue(key: NDialogPart.self, value: .body)
            }
            .clipShape(NDialogInside(radius: look.radius))
            .layoutValue(key: NDialogPart.self, value: .inside)
        case .view:
            NDialogColumn(flow: flow, placed: watch.placed, overflow: overflow) { column(look, flow) }
                .clipShape(NDialogInside(radius: look.radius))
                .layoutValue(key: NDialogPart.self, value: .inside)
        case .message, .form, .panel:
            column(look, flow)
        }
    }

    @ViewBuilder
    private func column(_ look: NDialogLook, _ flow: NDialogFlow) -> some View {
        topOf(look, flow)
        footnote().layoutValue(key: NDialogPart.self, value: .footnote)
        actions().layoutValue(key: NDialogPart.self, value: .actions)
    }

    /// The title or head, the toolbar, and the body, which may scroll.
    @ViewBuilder
    private func topOf(_ look: NDialogLook, _ flow: NDialogFlow) -> some View {
        if hasHead {
            NDialogHead(
                title: title, subtitle: subtitle, icon: icon, iconTone: iconTone,
                size: look.boxed ? .panel : .normal, onClose: look.boxed && dismissible ? { close() } : nil
            )
            .layoutValue(key: NDialogPart.self, value: .head)
        } else {
            heading(look)
        }
        toolbar().layoutValue(key: NDialogPart.self, value: .toolbar)
        if scrolls {
            ScrollView(.vertical) { flow.stack { content() } }
                .layoutValue(key: NDialogPart.self, value: .scroller)
        } else {
            content().layoutValue(key: NDialogPart.self, value: .body)
        }
    }

    /// The title that moves the dialog, as wide as its column, to be grabbed anywhere on its line.
    @ViewBuilder
    private func heading(_ look: NDialogLook) -> some View {
        if movable {
            handle(
                NTextCanvas(spec: look.title)
                    .accessibilityLabel(title)
                    .accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity, alignment: .leading)
            )
            .layoutValue(key: NDialogPart.self, value: .title)
        }
    }

    /// Drag it to move the dialog, double-click it to center the dialog again.
    @ViewBuilder
    private func handle(_ title: some View) -> some View {
        if movable {
            title
                .contentShape(Rectangle())
                .modifier(NHoverHelp(text: "Drag to move, double-click to center"))
                .onHover { inside in
                    watch.onTitle = inside
                    if move == nil {
                        watch.point(inside ? .openHand : nil)
                    }
                }
                .gesture(drag)
                .onTapGesture(count: 2) { offset = .zero }
        } else {
            title
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .global)
            .onChanged { drag in
                let start =
                    move
                    ?? NDialogMove(offset: offset, box: watch.box.offsetBy(dx: offset.width, dy: offset.height))
                if move == nil {
                    move = start
                    watch.point(.closedHand)
                }
                offset = start.moved(
                    by: drag.translation, room: watch.room, keepVisible: GMDialogTokens.keepVisible)
            }
            .onEnded { _ in
                move = nil
                watch.point(watch.onTitle ? .openHand : nil)
            }
    }
}
