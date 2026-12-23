import AppKit
import NibtreeTokens
import SwiftUI

/// A find bar floating over the top right of a view that is not an editor, such as the terminal: the Swift side of
/// ui/web `FloatingFindBar` (docs/components/FloatingFindBar.md). The field with its toggles, the match counter,
/// previous, next and close; `problem` (no match, a bad regex) tints it red.
///
/// Put it in an overlay of the view: like the web's absolutely placed box it takes the whole room and draws the bar at
/// the corner, inset by the tokens, so clicks beside it reach the view. One canvas draws all but the toggles; a click,
/// typing or `NFindBarControl.focus` turns the field into SwiftUI's own text field until the keyboard goes elsewhere.
/// The buttons never take it.
///
/// Return goes to the next match, Shift+Return the previous, Escape closes, unless the caller passes `onkeydown` to run
/// its own keys (the terminal's): true keeps the key from the field, like the web's `preventDefault`. The web's
/// `element`, for focus, is an `NFindBarControl` here (`control(_:)`).
public struct NFloatingFindBar: View {
    private let query: Binding<String>?
    private let options: Binding<NSearchOptions>?
    private let counter: String
    private let problem: Bool
    private let label: String
    private let titles: NFloatingFindBarTitles
    private let toggleTitles: NSearchToggleTitles
    private let onsearch: ((String, NSearchOptions) -> Void)?
    private let onnext: (() -> Void)?
    private let onprevious: (() -> Void)?
    private let onclose: (() -> Void)?
    private let onkeydown: ((NSEvent) -> Bool)?
    private var controller: NFindBarControl?
    @State private var ownQuery = ""
    @State private var ownOptions = NSearchOptions()
    @State private var editing = false
    @State private var hovered: NFloatingFindBarButton?
    @State private var watch = NFindBarWatch()

    public init(
        query: Binding<String>? = nil, options: Binding<NSearchOptions>? = nil, counter: String = "",
        problem: Bool = false, label: String = "Find", titles: NFloatingFindBarTitles = .init(),
        toggleTitles: NSearchToggleTitles = .init(), onsearch: ((String, NSearchOptions) -> Void)? = nil,
        onnext: (() -> Void)? = nil, onprevious: (() -> Void)? = nil, onclose: (() -> Void)? = nil,
        onkeydown: ((NSEvent) -> Bool)? = nil
    ) {
        self.query = query
        self.options = options
        self.counter = counter
        self.problem = problem
        self.label = label
        self.titles = titles
        self.toggleTitles = toggleTitles
        self.onsearch = onsearch
        self.onnext = onnext
        self.onprevious = onprevious
        self.onclose = onclose
        self.onkeydown = onkeydown
    }

    /// The bar with its field's focus in `control`; the bar has the `find` field only.
    public func control(_ control: NFindBarControl) -> Self {
        var bar = self
        bar.controller = control
        return bar
    }

    public var body: some View {
        bar(
            NFloatingFindBarLook(
                query: queryValue.wrappedValue, counter: counter, problem: problem, titles: titles))
    }

    private func bar(_ look: NFloatingFindBarLook) -> some View {
        if editing {
            // The callbacks of this update, not of the one the field got the keyboard with.
            watch.onKey = { event, _ in press(event) }
        }
        return NFloatingFindBarFrame(look: look) {
            NFloatingFindBarFace(
                look: look, editing: editing, hovered: hovered, point: { point(at: $0, look: look) },
                press: { run($0, look: look) })
            field(look)
            NSearchToggles(options: toggles, compact: true, titles: toggleTitles)
                .layoutValue(key: NFloatingFindBarSlot.self, value: .toggles)
        }
        .onAppear(perform: listen)
        .onDisappear {
            watch.stop()
            watch.onKey = nil
            editing = false
            controller?.detach()
            point(at: nil, look: look)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private func field(_ look: NFloatingFindBarLook) -> some View {
        if editing {
            NFindBarInput(
                field: .find, label: label, prompt: NFloatingFindBarLook.placeholder, text: typed, font: look.font,
                watch: watch
            ) {
                editing = false
                watch.onKey = nil
            }
            .layoutValue(key: NFloatingFindBarSlot.self, value: .input)
        } else {
            NFindBarRest(label: label, text: typed, onKey: { press($0) }) {
                watch.selects = false
                editing = true
            }
            .layoutValue(key: NFloatingFindBarSlot.self, value: .rest)
        }
    }
}

extension NFloatingFindBar {
    private var queryValue: Binding<String> { query ?? $ownQuery }
    private var optionsValue: Binding<NSearchOptions> { options ?? $ownOptions }

    /// The query, telling the caller what the user typed. A text field may set the text it already has.
    private var typed: Binding<String> {
        let (text, options) = (queryValue, optionsValue)
        return Binding(
            get: { text.wrappedValue },
            set: { now in
                guard now != text.wrappedValue else {
                    return
                }
                text.wrappedValue = now
                onsearch?(now, options.wrappedValue)
            })
    }

    private var toggles: Binding<NSearchOptions> {
        let (text, options) = (queryValue, optionsValue)
        return Binding(
            get: { options.wrappedValue },
            set: { now in
                options.wrappedValue = now
                onsearch?(text.wrappedValue, now)
            })
    }

    private func listen() {
        guard let controller else {
            return
        }
        // Not `self`, which holds the control.
        let (editing, watch) = ($editing, watch)
        controller.attach { _, select in
            if !editing.wrappedValue {
                watch.selects = select
                editing.wrappedValue = true
            } else if select {
                NFindBarWatch.putCaret(selecting: true)
            }
        }
    }

    /// The pointer moved on to `button`: it lights up and its tooltip shows.
    private func point(at button: NFloatingFindBarButton?, look: NFloatingFindBarLook) {
        guard button != hovered else {
            return
        }
        if let hovered {
            NHoverHelpHost.hide(look.title(hovered))
        }
        hovered = button
        if let button {
            NHoverHelpHost.show(look.title(button))
        }
    }

    /// A click on `button`.
    private func run(_ button: NFloatingFindBarButton, look: NFloatingFindBarLook) {
        guard look.isEnabled(button) else {
            return
        }
        switch button {
        case .previous: onprevious?()
        case .next: onnext?()
        case .close: onclose?()
        }
    }

    /// Whether the caller or the bar used the field's key.
    private func press(_ event: NSEvent) -> Bool {
        if let onkeydown {
            return onkeydown(event)
        }
        let action = NFindBarLogic.action(
            NCrumbKey(event), shift: event.modifierFlags.contains(.shift),
            composing: NFindBarWatch.isComposing(event))
        switch action {
        case .next: onnext?()
        case .previous: onprevious?()
        case .close: onclose?()
        case nil: return false
        }
        return true
    }
}
