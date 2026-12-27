import AppKit
import NibtreeTokens
import SwiftUI

/// The editor's find and replace bar: the Swift side of ui/web `FindBar` (docs/components/FindBar.md). A chevron shows
/// Replace, the find field has its toggles, the counter has previous and next after it, and close is at the end.
/// `problem` (such as a bad regex) tints the field red. A narrow bar drops its least used buttons, then the counter.
///
/// One canvas draws all but the toggles; from the first press, Tab or `NFindBarControl.focus` on a field has an
/// `NInputBox` for the text being typed. The buttons never take the keyboard.
///
/// Return goes to the next match, Shift+Return the previous, Escape closes, unless the caller passes `onkeydown` to run
/// its own keys: true keeps the key from the field, like the web's `preventDefault`. The web's `focus()` is on
/// `NFindBarControl` (`control(_:)`).
public struct NFindBar: View {
    private let query: Binding<String>?
    private let replacement: Binding<String>?
    private let options: Binding<NSearchOptions>?
    private let showReplace: Binding<Bool>?
    private let editable: Bool
    private let current: Int
    private let total: Int
    private let counter: String?
    private let active: Bool?
    private let problem: String?
    private let label: String
    private let titles: NFindBarTitles
    private let toggleTitles: NSearchToggleTitles
    private let onsearch: ((String, NSearchOptions) -> Void)?
    private let onreplaceinput: ((String) -> Void)?
    private let ontogglereplace: ((Bool) -> Void)?
    private let onkeydown: ((NSEvent, NFindField) -> Bool)?
    private let onnext: (() -> Void)?
    private let onprevious: (() -> Void)?
    private let onreplace: (() -> Void)?
    private let onreplaceall: (() -> Void)?
    private let onselectall: (() -> Void)?
    private let onexclude: (() -> Void)?
    private let onclose: (() -> Void)?
    private var controller: NFindBarControl?
    @State private var ownQuery = ""
    @State private var ownReplacement = ""
    @State private var ownOptions = NSearchOptions()
    @State private var ownShowReplace = false
    @State private var uses: [NFindField: NInputUse] = [:]
    @State private var hovered: NFindBarPart?
    @State private var watch = NFindBarWatch()

    public init(
        query: Binding<String>? = nil, replacement: Binding<String>? = nil, options: Binding<NSearchOptions>? = nil,
        showReplace: Binding<Bool>? = nil, editable: Bool = true, current: Int = 0, total: Int = 0,
        counter: String? = nil, active: Bool? = nil, problem: String? = nil, label: String = "Find in file",
        titles: NFindBarTitles = .init(), toggleTitles: NSearchToggleTitles = .init(),
        onsearch: ((String, NSearchOptions) -> Void)? = nil, onreplaceinput: ((String) -> Void)? = nil,
        ontogglereplace: ((Bool) -> Void)? = nil, onkeydown: ((NSEvent, NFindField) -> Bool)? = nil,
        onnext: (() -> Void)? = nil, onprevious: (() -> Void)? = nil, onreplace: (() -> Void)? = nil,
        onreplaceall: (() -> Void)? = nil, onselectall: (() -> Void)? = nil, onexclude: (() -> Void)? = nil,
        onclose: (() -> Void)? = nil
    ) {
        self.query = query
        self.replacement = replacement
        self.options = options
        self.showReplace = showReplace
        self.editable = editable
        self.current = current
        self.total = total
        self.counter = counter
        self.active = active
        self.problem = problem
        self.label = label
        self.titles = titles
        self.toggleTitles = toggleTitles
        self.onsearch = onsearch
        self.onreplaceinput = onreplaceinput
        self.ontogglereplace = ontogglereplace
        self.onkeydown = onkeydown
        self.onnext = onnext
        self.onprevious = onprevious
        self.onreplace = onreplace
        self.onreplaceall = onreplaceall
        self.onselectall = onselectall
        self.onexclude = onexclude
        self.onclose = onclose
    }

    /// The bar with its `focus(_:select:)` in `control`.
    public func control(_ control: NFindBarControl) -> Self {
        var bar = self
        bar.controller = control
        return bar
    }

    public var body: some View {
        let text = queryValue.wrappedValue
        bar(
            NFindBarLook(
                query: text, replacement: replacementValue.wrappedValue,
                counter: counter ?? problem ?? NFindBarLogic.counter(query: text, current: current, total: total),
                problem: problem, editable: editable, replaceOpen: editable && openValue.wrappedValue,
                active: active ?? (total > 0), selectAll: onselectall != nil, exclude: onexclude != nil,
                titles: titles))
    }

    private func bar(_ look: NFindBarLook) -> some View {
        if editing != nil {
            // The callbacks of this update, not of the one the field got the keyboard with.
            watch.onKey = { press($0, in: $1) }
        }
        let typed = uses.first { $0.value.phase == .typing }?.key
        return NFindBarFrame(look: look) {
            NFindBarFace(look: look, editing: editing, typed: typed, hovered: hovered) { run($0, look: look) }
            field(.find, look: look)
            NSearchToggles(options: toggles, compact: true, titles: toggleTitles)
                .layoutValue(key: NFindBarSlot.self, value: .toggles)
            if look.replaceOpen {
                field(.replace, look: look)
            }
        }
        // `align-self: stretch`, even where the column keeps its children at their own width.
        .layoutValue(key: NStackAlignSelf.self, value: .stretch)
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            if case .active(let spot) = phase {
                point(at: look.part(at: spot), look: look)
            } else {
                point(at: nil, look: look)
            }
        }
        .onTapGesture(coordinateSpace: .local) { spot in
            if let part = look.part(at: spot) {
                run(part, look: look)
            }
        }
        .onChange(of: look.replaceOpen) { _, open in
            if !open {
                uses[.replace] = nil
            }
        }
        .onAppear(perform: listen)
        .onDisappear {
            watch.stop()
            watch.onKey = nil
            uses = [:]
            controller?.detach()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private func field(_ field: NFindField, look: NFindBarLook) -> some View {
        let (name, use) = (look.name(.field(field)), Self.use(field, in: $uses))
        let hand = use.wrappedValue.hand
        NFindBarRest(
            label: name, text: typed(field), isUsed: hand != nil, textLeft: NFindBarGeometry.textLeft(field),
            take: { use.take($0) }
        )
        .layoutValue(key: NFindBarSlot.self, value: .rest(field))
        if let hand {
            NFindBarInput(
                field: field, hand: hand, label: name, placeholder: name, text: typed(field), font: look.font,
                line: look.line, watch: watch,
                onFocus: {
                    controller?.heard(field, hasKeyboard: $0)
                    uses[field]?.heard(focus: $0)
                }
            )
            .layoutValue(key: NFindBarSlot.self, value: .input(field))
        }
    }
}

extension NFindBar {
    private var queryValue: Binding<String> { query ?? $ownQuery }
    private var replacementValue: Binding<String> { replacement ?? $ownReplacement }
    private var optionsValue: Binding<NSearchOptions> { options ?? $ownOptions }
    private var openValue: Binding<Bool> { showReplace ?? $ownShowReplace }

    /// A field's text, telling the caller what the user typed. A text field may set the text it already has.
    private func typed(_ field: NFindField) -> Binding<String> {
        let text = field == .find ? queryValue : replacementValue
        return Binding(
            get: { text.wrappedValue },
            set: { now in
                guard now != text.wrappedValue else {
                    return
                }
                text.wrappedValue = now
                if field == .find {
                    onsearch?(now, optionsValue.wrappedValue)
                } else {
                    onreplaceinput?(now)
                }
            })
    }

    private var toggles: Binding<NSearchOptions> {
        let options = optionsValue
        return Binding(
            get: { options.wrappedValue },
            set: { now in
                options.wrappedValue = now
                onsearch?(queryValue.wrappedValue, now)
            })
    }

    /// The field that has the keyboard, or is about to.
    private var editing: NFindField? { uses.first { $0.value.isLit }?.key }

    private static func use(_ field: NFindField, in uses: Binding<[NFindField: NInputUse]>) -> Binding<NInputUse> {
        Binding(
            get: { uses.wrappedValue[field] ?? NInputUse() },
            set: { uses.wrappedValue[field] = $0 })
    }

    private func listen() {
        guard let controller else {
            return
        }
        // Not `self`, which holds the control.
        let uses = $uses
        controller.attach { field, select in
            let use = Self.use(field, in: uses)
            if select || !use.wrappedValue.isLit {
                use.take(select ? .all : .end)
            }
        }
    }

    /// The pointer moved on to `part`: its tooltip shows, and a button lights up.
    private func point(at part: NFindBarPart?, look: NFindBarLook) {
        guard part != hovered else {
            return
        }
        if let title = hovered.flatMap({ look.title($0) }) {
            NHoverHelpHost.hide(title)
        }
        hovered = part
        if let title = part.flatMap({ look.title($0) }) {
            NHoverHelpHost.show(title)
        }
    }

    /// A click on `part`.
    private func run(_ part: NFindBarPart, look: NFindBarLook) {
        guard look.isEnabled(part) else {
            return
        }
        switch part {
        case .field:
            // Its box takes the press.
            break
        case .showReplace:
            let open = !openValue.wrappedValue
            openValue.wrappedValue = open
            ontogglereplace?(open)
        case .previous: onprevious?()
        case .next: onnext?()
        case .selectAll: onselectall?()
        case .close: onclose?()
        case .replace: onreplace?()
        case .replaceAll: onreplaceall?()
        case .exclude: onexclude?()
        }
    }

    /// Whether the caller or the bar used a field's key.
    private func press(_ event: NSEvent, in field: NFindField) -> Bool {
        if let onkeydown {
            return onkeydown(event, field)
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
