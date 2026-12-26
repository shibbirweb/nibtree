import NibtreeCode
import SwiftUI

/// A 3-way merge: your version, the editable result and theirs, side by side. The Swift side of ui/web `MergeView`
/// (docs/components/MergeView.md). Use it to resolve a conflicted file. Each chunk has its color through the text and
/// the line numbers, and ribbons join it across the gaps. The panes scroll as one.
///
/// The app works out the `chunks` and applies them: a side's Apply and Ignore buttons, beside its numbers, show only
/// with their handler (`onapply`, `onignore`), which gets the chunk's place in the list and the side. The app then sets
/// `result` and `chunks` anew. Without a `result` the pane keeps its text itself.
///
/// One canvas draws each pane at rest. All three become macOS text views once the pointer is over them, the result gets
/// the keyboard, a text does not fit or the app has `extensions`. Those get every pane's text view and are read once.
public struct NMergeView: View {
    private let left: String
    @Binding private var result: String
    private let right: String
    private let chunks: [NMergeChunk]
    private let labels: NMergeLabels
    private let fileName: String
    private let language: NCodeLanguage
    private let height: NViewHeight
    private let label: String
    private let extensions: [NCodeEditorExtension]
    private let onapply: ((Int, NConnectorSide) -> Void)?
    private let onignore: ((Int, NConnectorSide) -> Void)?
    @State private var live = false
    /// It became live by the keyboard or a click, so the result takes the keyboard.
    @State private var takesKeyboard = false
    @State private var scroll = NMergeScroll()
    @FocusState private var focused: Bool

    public init(
        left: String, result: Binding<String> = .constant(""), right: String, chunks: [NMergeChunk],
        labels: NMergeLabels = NMergeLabels(), fileName: String = "", language: NCodeLanguage = .plain,
        height: NViewHeight = .fill, label: String, extensions: [NCodeEditorExtension] = [],
        onapply: ((Int, NConnectorSide) -> Void)? = nil, onignore: ((Int, NConnectorSide) -> Void)? = nil
    ) {
        self.left = left
        _result = result
        self.right = right
        self.chunks = chunks
        self.labels = labels
        self.fileName = fileName
        self.language = language
        self.height = height
        self.label = label
        self.extensions = extensions
        self.onapply = onapply
        self.onignore = onignore
    }

    public var body: some View {
        let extents = extents
        let rows = NMergeRows(height: NCodeEditorLook.line.height, padding: NCodeEditorLook.paddingY)
        NMergeFrame(
            label: label, labels: labels, fileName: fileName, height: height,
            leftRibbons: rows.ribbons(chunks, from: .left, to: .result, in: extents),
            rightRibbons: rows.ribbons(chunks, from: .result, to: .right, in: extents)
        ) {
            pane(.left)
        } result: {
            pane(.result)
        } right: {
            pane(.right)
        }
        .onHover { inside in
            if inside && !live {
                live = true
            }
        }
        .onAppear {
            if !extensions.isEmpty {
                live = true
            }
        }
        .layoutValue(key: NStackGrows.self, value: height.points == nil)
        .layoutValue(key: NStackShrinks.self, value: height.points == nil)
        .layoutValue(key: NStackAlignSelf.self, value: .stretch)
    }

    /// Where the ribbons go. The live panes tell it themselves, so no page is made for each letter typed.
    private var extents: NMergeExtents {
        if live, let measured = scroll.extents {
            return measured
        }
        let extent = { (pane: NMergePane) in NMergeExtent(lines: page(pane).rows.count) }
        return NMergeExtents(left: extent(.left), result: extent(.result), right: extent(.right))
    }

    private func value(_ pane: NMergePane) -> String {
        switch pane {
        case .left: left
        case .result: result
        case .right: right
        }
    }

    private func page(_ pane: NMergePane) -> NCodePage { NCodePage.shared(value(pane), language: language) }

    private func name(_ pane: NMergePane) -> String {
        switch pane {
        case .left: "\(label): \(labels.left)"
        case .result: "\(label): \(labels.result)"
        case .right: "\(label): \(labels.right)"
        }
    }

    /// A side's buttons from left to right: Apply is next to the numbers, on the result's side.
    private func actions(_ pane: NMergePane) -> [NMergePaneLook.Action] {
        let outward: [NMergePaneLook.Action] =
            (onapply == nil ? [] : [.apply]) + (onignore == nil ? [] : [.ignore])
        switch pane {
        case .left: return outward.reversed()
        case .result: return []
        case .right: return outward
        }
    }

    private func press(_ action: NMergePaneLook.Action, _ index: Int, in pane: NMergePane) {
        let side: NConnectorSide = pane == .left ? .left : .right
        switch action {
        case .apply: onapply?(index, side)
        case .ignore: onignore?(index, side)
        case .revert: break
        }
    }

    // MARK: Panes

    private func pane(_ pane: NMergePane) -> some View {
        Group {
            if live {
                NMergePaneMount(
                    props: props(pane), scroll: scroll, takesKeyboard: takesKeyboard && pane == .result)
            } else if pane == .result {
                resting(pane)
                    .contentShape(Rectangle())
                    .onTapGesture { takeKeyboard() }
                    .focusable(true, interactions: .edit)
                    .focusEffectDisabled()
                    .focused($focused)
                    .onChange(of: focused) { _, now in
                        if now {
                            takeKeyboard()
                        }
                    }
                    .accessibilityRepresentation {
                        TextEditor(text: $result).accessibilityLabel(name(pane))
                    }
            } else {
                resting(pane)
                    .accessibilityRepresentation { spoken(pane) }
            }
        }
        .layoutValue(key: NStackGrows.self, value: true)
        .layoutValue(key: NStackShrinks.self, value: true)
        .layoutValue(key: NStackAlignSelf.self, value: .stretch)
    }

    private func look(_ pane: NMergePane) -> NMergePaneLook {
        NMergePaneLook(pane: pane, chunks: chunks, actions: actions(pane), lines: page(pane).rows.count)
    }

    private func resting(_ pane: NMergePane) -> some View {
        let sheet = NMergePaneSheet(look: look(pane), page: page(pane))
        return NMergePaneRoom(sheet: sheet, overflow: NOptionListOverflow(scrolls: $live)) {
            NMergePaneFace(sheet: sheet)
        }
    }

    /// A side as VoiceOver reads it: its text, then its chunks' buttons.
    private func spoken(_ pane: NMergePane) -> some View {
        let look = look(pane)
        return VStack {
            Text(value(pane)).accessibilityLabel(name(pane)).accessibilityValue(value(pane))
            ForEach(look.buttons.indices, id: \.self) { place in
                let button = look.buttons[place]
                Button(look.title(button)) { press(button.action, button.index, in: pane) }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func takeKeyboard() {
        takesKeyboard = true
        live = true
    }

    private func props(_ pane: NMergePane) -> NMergePaneProps {
        let binding = $result
        var onedit: (@MainActor (String) -> Void)?
        if pane == .result {
            onedit = { text in binding.wrappedValue = text }
        }
        return NMergePaneProps(
            pane: pane, value: value(pane), language: language, chunks: chunks, actions: actions(pane),
            label: name(pane), extensions: extensions, onedit: onedit,
            onpress: { action, index in press(action, index, in: pane) })
    }
}
