import AppKit
import NibtreeTokens
import SwiftUI

/// A modal dialog over a dimmed window: a title, the content and the actions on the right: the Swift side of ui/web
/// `Dialog` (docs/components/Dialog.md). Put it in an overlay of the window's content: like the web's `position: fixed`
/// layer it takes the whole room, and clicks stay on it. It shows while `open` is true.
///
/// Escape and a click on the dim area close it unless `dismissible` is false; `onclose` hears that first and returns
/// false to keep it open. Cmd+Return (Ctrl+Return) runs `onsubmit`, and with `enterSubmits` a plain Return in a
/// one-line field does too. These keys work wherever the keyboard is, while no popover, menu or other dialog is over
/// this one.
///
/// It takes the keyboard when it opens and gives it back when it goes. A view's children sit in a row, the others' in a
/// column. The body scrolls once it does not fit; it starts over at that moment. `movable` works on the plain title and
/// on `contentTitle`, as on the web: a head with an icon, a subtitle or a close button does not move the dialog.
public struct NDialog<Content: View, Toolbar: View, Sidebar: View, Footnote: View, Actions: View>: View {
    private let open: Binding<Bool>
    private let title: String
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
    private let content: () -> Content
    private let toolbar: () -> Toolbar
    private let sidebar: () -> Sidebar
    private let footnote: () -> Footnote
    private let actions: () -> Actions
    @State private var watch = NDialogWatch()
    @State private var scrolls = false
    /// How far it was moved from its centered place; kept while it is closed, as on the web.
    @State private var offset = CGSize.zero
    @State private var move: NDialogMove?
    @FocusState private var focused: Bool
    @Environment(\.nibtreePalette) private var palette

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
        self.subtitle = subtitle
        self.icon = icon
        self.iconTone = iconTone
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
            dismissible: dismissible, canSubmit: onsubmit != nil, enterSubmits: enterSubmits)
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
        return NDialogRoom(look: look, watch: watch) {
            palette.color(.overlay)
                .contentShape(Rectangle())
                .onTapGesture {
                    if dismissible {
                        close()
                    }
                }
                .accessibilityHidden(true)
            box(look)
                .background { NPopupBox(radius: look.radius, shadow: shadow) }
                // Clicks on the dialog's own background stay on it.
                .contentShape(Rectangle())
                .onTapGesture {}
                .offset(offset)
                .environment(\.nibtreeCurrentColor, .text)
                .focused($focused)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(title)
                .accessibilityAddTraits(.isModal)
        }
        .zIndex(look.layer)
        .onAppear {
            watch.start(in: NPopoverWatch.currentWindow, level: look.layer)
            if watch.isRunning {
                listen()
                focused = true
            }
        }
        .onDisappear {
            if watch.isRunning {
                watch.stop()
                watch.giveBackSoon()
            }
            move = nil
            scrolls = false
        }
    }

    @ViewBuilder
    private func box(_ look: NDialogLook) -> some View {
        switch variant {
        case .split:
            split(look)
                // Exactly the size on offer: content too tall for it goes off the bottom.
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
                .clipShape(NDialogInside(radius: look.radius))
        case .view:
            column(look).clipShape(NDialogInside(radius: look.radius))
        case .message, .form, .panel:
            column(look)
        }
    }

    private func column(_ look: NDialogLook) -> some View {
        NDialogColumn(look: look, overflow: scrolls ? nil : NOptionListOverflow(scrolls: $scrolls)) {
            if icon != nil || !subtitle.isEmpty || look.boxed {
                NDialogHead(
                    title: title, subtitle: subtitle, icon: icon, iconTone: iconTone,
                    size: look.boxed ? .panel : .normal, onClose: look.boxed && dismissible ? { close() } : nil)
            } else {
                heading(look).padding(.bottom, GMDialogTokens.titleGap)
            }
            toolbar()
            main(look)
                .overlay(alignment: .top) {
                    if variant == .view {
                        palette.color(.borderStrong).frame(height: NDialogLook.border)
                    }
                }
                .layoutValue(key: NDialogPart.self, value: .body)
            foot(look)
        }
    }

    @ViewBuilder
    private func main(_ look: NDialogLook) -> some View {
        let row = variant == .view
        let stack = NStackLayout(
            axis: row ? .horizontal : .vertical, spacing: look.bodyGap, align: .stretch, justify: .start,
            insets: look.bodyInsets, fills: row)
        if scrolls {
            ScrollView(.vertical) { stack { content() } }
        } else {
            stack { content() }
        }
    }

    private func foot(_ look: NDialogLook) -> some View {
        let row = NStackLayout(axis: .horizontal, spacing: look.footGap, align: .center, justify: .end)
        return NDialogFoot(look: look) {
            footnote()
            row { actions() }.layoutValue(key: NDialogPart.self, value: .actions)
        }
        .background {
            if variant == .panel {
                NDialogLine()
            }
        }
    }

    private func split(_ look: NDialogLook) -> some View {
        let border = NDialogLook.border
        let columns = NStackLayout(
            axis: .horizontal, spacing: 0, align: .stretch, justify: .start,
            insets: EdgeInsets(top: border, leading: border, bottom: border, trailing: border), fills: true)
        let nav = NStackLayout(
            axis: .vertical, spacing: GMSpace.s1, align: .stretch, justify: .start, insets: look.navInsets,
            fills: true, width: GMSplitDialogTokens.navWidth)
        let main = NStackLayout(axis: .vertical, spacing: 0, align: .stretch, justify: .start, fills: true)
        return columns {
            nav {
                heading(look)
                    .padding(EdgeInsets(top: 0, leading: GMSpace.s4, bottom: GMSpace.s6, trailing: GMSpace.s4))
                sidebar()
            }
            .background(alignment: .trailing) { palette.color(.borderStrong).frame(width: border) }
            .background { palette.color(.panelAlt) }
            main {
                if !contentTitle.isEmpty {
                    handle(
                        NDialogHead(
                            title: contentTitle, size: .content, onClose: dismissible ? { close() } : nil))
                }
                content()
            }
            .layoutValue(key: NStackGrows.self, value: true)
        }
    }

    /// The plain title; a movable one is as wide as its column, to be grabbed anywhere on its line.
    @ViewBuilder
    private func heading(_ look: NDialogLook) -> some View {
        let words = NTextCanvas(spec: look.title)
            .accessibilityLabel(title)
            .accessibilityAddTraits(.isHeader)
        if movable {
            handle(words.frame(maxWidth: .infinity, alignment: .leading))
        } else {
            words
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
