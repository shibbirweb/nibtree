import AppKit
import NibtreeTokens
import SwiftUI

/// The editor's tab strip: the Swift side of ui/web `TabStrip` (docs/components/TabStrip.md). One row that scrolls
/// sideways (`scroll`, the wheel too), rows (`wrap`) or a lone centered name (`single`), `flat` or `rounded`. The
/// active tab is brought into view when it changes. Without `onClose` the tabs have no close button; with it a middle
/// click closes too, a pinned tab as well. `onUnpin` makes a pinned tab's button unpin it.
///
/// Like the web's buttons, the Tab key goes to each tab's name and then its close button, where Return and Space press.
///
/// With `onReorder` a dragged tab follows the pointer while the others slide aside; Escape cancels, and `fixed` tabs
/// are never dragged. `NReorder.movedItems` gives the new order. `onNew` shows a + after the tabs. It and
/// `onContextMenu` get the spot in the window where their `NMenu` opens. Other views after the tabs go in `trailing`.
public struct NTabStrip<Trailing: View>: View {
    let tabs: [NEditorTabData]
    @Binding private var active: String?
    private let label: String
    private let focused: Bool
    private let look: NTabStripLook
    private let newLabel: String
    private let onSelect: ((String) -> Void)?
    private let doubleAction: ((String) -> Void)?
    let onClose: ((String) -> Void)?
    let onUnpin: ((String) -> Void)?
    private let onContextMenu: ((String, CGPoint) -> Void)?
    private let onNew: ((CGPoint) -> Void)?
    private let onReorder: ((Int, Int) -> Void)?
    private let trailing: Trailing
    /// In one state: SwiftUI pays for each one.
    @State var kept = NTabStripKept(core: NTabStripCore(), pointer: NTabStripPointer())
    var core: NTabStripCore { kept.core }
    private var pointer: NTabStripPointer { kept.pointer }
    private var drag: NTabDrag? { get { kept.drag } nonmutating set { kept.drag = newValue } }
    var scrolls: Int { get { kept.scrolls } nonmutating set { kept.scrolls = newValue } }

    public init(
        tabs: [NEditorTabData], active: Binding<String?> = .constant(nil), label: String, focused: Bool = true,
        layout: NEditorTabLayout = .scroll, look: NEditorTabLookStyle = .flat, newLabel: String = "New tab",
        onSelect: ((String) -> Void)? = nil, doubleAction: ((String) -> Void)? = nil,
        onClose: ((String) -> Void)? = nil, onUnpin: ((String) -> Void)? = nil,
        onContextMenu: ((String, CGPoint) -> Void)? = nil, onNew: ((CGPoint) -> Void)? = nil,
        onReorder: ((Int, Int) -> Void)? = nil, @ViewBuilder trailing: () -> Trailing
    ) {
        self.tabs = tabs
        _active = active
        self.label = label
        self.focused = focused
        self.look = NTabStripLook(layout: layout, look: look)
        self.newLabel = newLabel
        self.onSelect = onSelect
        self.doubleAction = doubleAction
        self.onClose = onClose
        self.onUnpin = onUnpin
        self.onContextMenu = onContextMenu
        self.onNew = onNew
        self.onReorder = onReorder
        self.trailing = trailing()
    }

    /// While dragging, the tabs in the order a drop would give.
    private var shown: [NEditorTabData] {
        drag.map { NReorder.movedItems(tabs, from: $0.from, to: $0.to) } ?? tabs
    }

    public var body: some View {
        if core.isListening {
            core.listen { event in passes(event) }
        }
        return strip
            .clipShape(NTabStripInside())
            .background { face }
            .contentShape(Rectangle())
            .modifier(
                NTabStripKeyboard(isUsable: !tabs.isEmpty, gained: { enter(backward: $0) }, pressed: { press($0) }))
            .gesture(dragging, including: onReorder == nil ? .subviews : .all)
            .onContinuousHover { phase in hovered(phase) }
            .onDisappear {
                stopDrag()
                core.hovering = false
                core.stopListening()
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
    }

    private var strip: some View {
        let shown = shown
        return NTabStripLayout(look: look, core: core, ids: shown.map(\.id), active: active, scrolls: scrolls) {
            ForEach(shown, id: \.id) { tab in
                view(of: tab, lifted: false)
                    .opacity(tab.id == drag?.id ? 0 : 1)
                    .layoutValue(key: NTabStripPart.self, value: .tab)
            }
            if let onNew {
                NTabStripNew(label: newLabel, action: onNew)
                    .layoutValue(key: NTabStripPart.self, value: .newTab)
            }
            trailing
            lifted
        }
    }

    private func view(of tab: NEditorTabData, lifted: Bool) -> NEditorTab {
        NEditorTab(
            tab: tab, active: tab.id == active, focused: focused, layout: look.layout, look: look.look, lifted: lifted,
            closable: onClose != nil, onSelect: { select(tab.id) }, doubleAction: { doubleAction?(tab.id) },
            onClose: { onClose?(tab.id) }, onUnpin: onUnpin == nil ? nil : { onUnpin?(tab.id) }
        )
        .keyboard(on: kept.spot?.tabId == tab.id && !lifted ? kept.spot?.part : nil)
    }

    /// The dragged tab over the others, whose own place stays empty.
    @ViewBuilder
    private var lifted: some View {
        if let drag, let tab = tabs.first(where: { $0.id == drag.id }) {
            NTabStripLifted(pointer: pointer, size: drag.box.size, tab: view(of: tab, lifted: true))
                .layoutValue(key: NTabStripPart.self, value: .lifted)
        }
    }

    private var face: some View {
        let look = look
        return Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                context.withCGContext { cg in
                    look.draw(size: size, palette: palette, in: cg)
                }
            }
        }
    }

    func select(_ tabId: String) {
        active = tabId
        onSelect?(tabId)
    }
}

extension NTabStrip {
    // MARK: Events

    private func hovered(_ phase: HoverPhase) {
        switch phase {
        case .active(let spot):
            core.hovering = true
            if drag == nil {
                core.spot = spot
            }
            core.listen { event in passes(event) }
        case .ended:
            core.hovering = false
            if drag == nil {
                core.stopListening()
            }
        }
    }

    /// Whether an event goes on to the app, after the strip used it.
    private func passes(_ event: NSEvent) -> Bool {
        switch event.type {
        case .keyDown:
            guard event.keyCode == Self.escapeKey, drag != nil else {
                return true
            }
            stopDrag()
            core.ignoresPress = true
            return false
        case .scrollWheel:
            let step = NTabDrag.wheelStep(
                deltaX: event.scrollingDeltaX, deltaY: event.scrollingDeltaY, exact: event.hasPreciseScrollingDeltas,
                held: !event.modifierFlags.isDisjoint(with: [.command, .control]))
            return !scroll(by: step)
        case .otherMouseDown:
            core.middlePressed = event.buttonNumber == Self.middleButton ? tabUnderPointer : nil
            return true
        case .otherMouseUp:
            let pressed = core.middlePressed
            core.middlePressed = nil
            if event.buttonNumber == Self.middleButton, let pressed, pressed == tabUnderPointer {
                onClose?(pressed)
            }
            return true
        case .rightMouseDown:
            return !openMenu(event)
        case .leftMouseDown:
            return !(event.modifierFlags.contains(.control) && openMenu(event))
        default:
            return true
        }
    }

    private static var escapeKey: UInt16 { 53 }
    private static var middleButton: Int { 2 }

    private var tabUnderPointer: String? { core.tab(at: core.spot).map { core.ids[$0] } }

    /// Tells the app of a right click on a tab; returns whether there was one to tell.
    private func openMenu(_ event: NSEvent) -> Bool {
        guard let onContextMenu, let tabId = tabUnderPointer, let window = event.window,
            let spot = NPopoverWatch.spot(event.locationInWindow, in: window)
        else {
            return false
        }
        onContextMenu(tabId, spot)
        return true
    }

    /// Scrolls a single row, and a drag's target with it; returns whether it moved.
    private func scroll(by step: CGFloat) -> Bool {
        guard look.layout == .scroll, step != 0, core.scroll(by: step) else {
            return false
        }
        scrolls += 1
        follow(core.spot)
        return true
    }

    // MARK: Dragging

    private var dragging: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .local)
            .onChanged { value in dragged(from: value.startLocation, to: value.location) }
            .onEnded { _ in dropped() }
    }

    private func dragged(from start: CGPoint, to spot: CGPoint) {
        guard !core.ignoresPress else {
            return
        }
        if drag == nil {
            guard let index = grabbed(at: start) else {
                core.ignoresPress = true
                return
            }
            guard hypot(spot.x - start.x, spot.y - start.y) > NReorder.dragThreshold else {
                return
            }
            drag = NTabDrag(id: tabs[index].id, from: index, boxes: core.boxes, start: core.inContent(start))
            core.listen { event in passes(event) }
            core.startDrag { scrollAtEdge() }
        }
        follow(spot)
    }

    /// The tab a press at `spot` would drag: not a fixed one, nor a press on a close button.
    private func grabbed(at spot: CGPoint) -> Int? {
        guard look.layout != .single, tabs.count > 1, let index = core.tab(at: spot), tabs.indices.contains(index),
            !tabs[index].fixed
        else {
            return nil
        }
        let closes = onClose != nil && look.close(in: core.boxes[index]).contains(core.inContent(spot))
        return closes ? nil : index
    }

    /// The dragged tab goes with the pointer at once; the others slide when the place it would land changes.
    private func follow(_ spot: CGPoint) {
        guard var next = drag else {
            return
        }
        core.spot = spot
        let (point, wrapped) = (core.inContent(spot), look.layout == .wrap)
        let corner = next.corner(at: point, content: core.content, wrapped: wrapped)
        pointer.corner = CGPoint(x: corner.x - core.offset, y: corner.y)
        next.gap = NTabDrag.gap(boxes: next.boxes, at: point, wrapped: wrapped)
        if next != drag {
            withAnimation(.easeOut(duration: NTabDrag.slide)) { drag = next }
        }
    }

    /// Every frame of a drag: near a single row's ends the strip scrolls.
    private func scrollAtEdge() {
        _ = scroll(by: NTabDrag.edgeStep(x: core.spot.x, left: 0, right: core.width))
    }

    private func dropped() {
        core.ignoresPress = false
        let landed = drag
        stopDrag()
        if let landed, landed.to != landed.from {
            onReorder?(landed.from, landed.to)
        }
    }

    private func stopDrag() {
        core.endDrag()
        if drag != nil {
            drag = nil
        }
        if !core.hovering {
            core.stopListening()
        }
    }
}
