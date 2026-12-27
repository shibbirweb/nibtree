import AppKit
import NibtreeTokens
import SwiftUI

/// The list under a breadcrumb: a filter field, then the folder's entries in their git colors, or a message: the Swift
/// side of ui/web `CrumbPopup` (docs/components/CrumbPopup.md). The field has the keyboard. The arrows, Ctrl+N and
/// Ctrl+P, the Page keys, Home and End move, Return picks and Escape closes. The caller filters `entries` by `query`;
/// without the bindings the popup keeps the text and the highlight itself.
///
/// With `anchor`, put it in an overlay of the window's content while it is open: it fills that room, draws only the
/// list, under the crumb or above it, and lets everything else through. `anchor` is the crumb's frame in that room. A
/// press outside the list and the crumb calls `onleave` then, or `onclose` without it; the web's caller asks
/// `contains`.
/// Without `anchor` the list is as wide as its place. `NBreadcrumbs.list` knows the crumb's frame.
///
/// `onpick` runs on a click or Return: read `NSEvent.modifierFlags` there to open to the side. `onkeydown` runs before
/// the list's own keys; true keeps the key from the list and the field, like the web's `preventDefault`.
public struct NCrumbPopup: View {
    private let look: NCrumbPopupLook
    private let query: Binding<String>?
    private let selected: Binding<Int>?
    private let label: String
    private let anchor: CGRect?
    private let onpick: (NCrumbEntry) -> Void
    private let onkeydown: ((NSEvent) -> Bool)?
    private let onclose: (() -> Void)?
    private let onleave: (() -> Void)?
    private var returns: (() -> Bool)?
    @State private var ownQuery = ""
    @State private var ownSelected = 0
    @State private var editing = false
    @State private var watch = NCrumbPopupWatch()
    @FocusState private var typing: Bool
    @Environment(\.nibtreePalette) private var palette
    @Environment(\.nibtreeCrumbBar) private var bar

    public init(
        entries: [NCrumbEntry], query: Binding<String>? = nil, selected: Binding<Int>? = nil,
        placeholder: String = "Filter", message: String = "", error: Bool = false, note: String = "", label: String,
        anchor: CGRect? = nil, onpick: @escaping (NCrumbEntry) -> Void, onkeydown: ((NSEvent) -> Bool)? = nil,
        onclose: (() -> Void)? = nil, onleave: (() -> Void)? = nil
    ) {
        look = NCrumbPopupLook(entries: entries, placeholder: placeholder, message: message, error: error, note: note)
        self.query = query
        self.selected = selected
        self.label = label
        self.anchor = anchor
        self.onpick = onpick
        self.onkeydown = onkeydown
        self.onclose = onclose
        self.onleave = onleave
    }

    /// Whether the view that had the keyboard gets it back, asked when the popup goes. By itself it does after Escape.
    public func returningKeyboard(_ returns: @escaping () -> Bool) -> Self {
        var popup = self
        popup.returns = returns
        return popup
    }

    private var text: String { query?.wrappedValue ?? ownQuery }
    private var highlighted: Int { selected?.wrappedValue ?? ownSelected }

    private func highlight(_ index: Int) {
        if let selected {
            selected.wrappedValue = index
        } else {
            ownSelected = index
        }
    }

    public var body: some View {
        if watch.isRunning {
            // The entries and callbacks of this update, not of the one the popup opened with.
            listen()
        }
        return Group {
            if let anchor {
                GeometryReader { room in
                    let place = NCrumbPlace(crumb: anchor, room: room.size)
                    let height = look.height(most: place.maxHeight)
                    panel(most: place.maxHeight)
                        .frame(width: max(0, place.width), height: height)
                        .padding(.leading, place.left)
                        .padding(.top, place.top(height: height))
                }
                .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { watch.room = $0 }
            } else {
                panel(most: nil)
            }
        }
    }

    private func listen() {
        watch.crumb = anchor
        watch.onKey = { press($0) }
        watch.bar = bar
        watch.onLeave = { (onleave ?? onclose)?() }
    }

    private func press(_ event: NSEvent) -> Bool {
        if onkeydown?(event) ?? false {
            return true
        }
        let entries = look.entries
        guard let key = NCrumbKey(event),
            let action = key.action(selected: highlighted, count: entries.count, query: text)
        else {
            return false
        }
        watch.escaped = action == .close
        switch action {
        case .select(let index):
            watch.pointed = nil
            watch.resting = NSEvent.mouseLocation
            highlight(index)
        case .pick:
            onpick(entries[highlighted])
        case .close:
            onclose?()
        case .keep:
            break
        }
        return true
    }

    /// The pointer is over an entry, or over none.
    private func point(at index: Int?) {
        watch.show(help: index.flatMap { look.entries[$0].title })
        guard let index, index != highlighted, watch.resting != NSEvent.mouseLocation else {
            return
        }
        watch.resting = nil
        watch.pointed = index
        highlight(index)
    }

    private func panel(most: CGFloat?) -> some View {
        let watch = watch
        let scrolls = look.scrolls(most: most)
        return NCrumbPopupFrame(look: look, most: most) {
            face(rows: !scrolls).layoutValue(key: NCrumbPopupPart.self, value: .face)
            if editing {
                field.layoutValue(key: NCrumbPopupPart.self, value: .field)
            }
            if scrolls {
                list.layoutValue(key: NCrumbPopupPart.self, value: .list)
            }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { watch.panel = $0 }
        .onAppear {
            watch.escaped = false
            watch.start(in: NPopoverWatch.currentWindow, waits: true)
            listen()
            // After the first frame: a picture drawn at once (ImageRenderer cannot draw an AppKit field) keeps the
            // canvas's text.
            DispatchQueue.main.async { editing = true }
        }
        .onDisappear {
            watch.stop()
            if returns?() ?? watch.escaped {
                watch.keyboard.giveBackSoon()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private var field: some View {
        let watch = watch
        return TextField(
            label, text: query ?? $ownQuery, prompt: Text(look.placeholder).foregroundStyle(palette.color(.textFaint))
        )
        .textFieldStyle(.plain)
        .font(NTypography.font(look.font))
        .foregroundStyle(palette.color(.text))
        .autocorrectionDisabled()
        .focused($typing)
        .onAppear {
            typing = true
            watch.takeKeyboard = { typing = true }
        }
        .onChange(of: typing) { _, now in
            watch.typing = now
            if now {
                watch.fieldIsReady()
            }
        }
    }

    /// The box, the field at rest and, while they fit, all the rows in one canvas. It is larger than the popup by the
    /// shadow's reach, where clicks go to the views below.
    private func face(rows: Bool) -> some View {
        let (look, highlighted) = (look, highlighted)
        let shown: String? = editing ? nil : text
        let reach = NPopupBox.reach
        return Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    cg.translateBy(x: reach, y: reach)
                    NCrumbPopupPaint(look: look, origin: look.placed.origin, palette: palette, scale: scale, cg: cg)
                        .popup(
                            size: CGSize(width: size.width - 2 * reach, height: size.height - 2 * reach),
                            query: shown, selected: highlighted, rows: rows)
                }
            }
        }
        .contentShape(Rectangle().inset(by: reach))
        .onContinuousHover { phase in
            if case .active(let spot) = phase, rows {
                point(at: look.row(at: CGPoint(x: spot.x - reach, y: spot.y - reach)))
            } else {
                point(at: nil)
            }
        }
        .onTapGesture(coordinateSpace: .local) { spot in
            if rows, let index = look.row(at: CGPoint(x: spot.x - reach, y: spot.y - reach)) {
                onpick(look.entries[index])
            } else {
                typing = true
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityChildren {
            if rows {
                ForEach(look.entries.indices, id: \.self) { index in
                    Button(look.entries[index].name) { onpick(look.entries[index]) }
                        .accessibilityAddTraits(index == highlighted ? .isSelected : [])
                }
                ForEach(look.words, id: \.text) { Text($0.text) }
            }
        }
    }

    /// The rows once they do not fit: only those in view are made.
    private var list: some View {
        let (look, highlighted, watch) = (look, highlighted, watch)
        let radius = GMRadius.control - NCrumbPopupLook.border
        return ScrollViewReader { proxy in
            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(look.entries.indices, id: \.self) { index in
                        NCrumbPopupRow(look: look, index: index, selected: index == highlighted)
                            .onContinuousHover { phase in
                                if case .active = phase {
                                    point(at: index)
                                } else {
                                    watch.show(help: nil)
                                }
                            }
                            .onTapGesture { onpick(look.entries[index]) }
                    }
                    ForEach(look.words, id: \.text) { NCrumbPopupWords(look: look, spec: $0) }
                }
                .padding(GMCrumbPopupTokens.listPadding)
            }
            .onAppear { proxy.scrollTo(highlighted) }
            .onChange(of: highlighted) { _, now in
                if watch.pointed != now {
                    proxy.scrollTo(now)
                }
            }
        }
        .clipShape(
            UnevenRoundedRectangle(bottomLeadingRadius: radius, bottomTrailingRadius: radius, style: .circular))
    }
}
