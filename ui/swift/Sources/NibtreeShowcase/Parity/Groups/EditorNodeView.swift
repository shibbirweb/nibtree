import NibtreeUI
import SwiftUI

extension EditorNode {
    /// The component, drawn straight into `ScenarioView`'s switch: a view of its own would cost every child a node.
    @MainActor @Erased
    var view: AnyView {
        switch self {
        case .mergeStackFrame(let props, let resultEnd):
            NMergeStackFrame(
                label: props.label, labels: props.labels, fileName: props.fileName,
                topHeight: .constant(props.topHeight), ratio: .constant(props.ratio)
            ) {
                EmptyView()
            } result: {
                EmptyView()
            } right: {
                EmptyView()
            } resultEnd: {
                ScenarioChildren(nodes: resultEnd)
            }
        case .zoomBar(let zoom, let fitted, let disabled, let fitTitle, let actualTitle):
            NZoomBar(
                zoom: .constant(zoom), fitted: fitted, disabled: disabled,
                fitTitle: fitTitle ?? "Fit the image in the view",
                actualTitle: actualTitle ?? "Show the image at its real size")
        case .fontSample(let props):
            NFontSample(
                lines: props.lines, label: props.label, variant: props.variant, fontFamily: props.fontFamily,
                fontSize: props.fontSize, fontWeight: props.fontWeight, boldWeight: props.boldWeight,
                letterSpacing: props.letterSpacing, lineHeight: props.lineHeight, ligatures: props.ligatures)
        case .codeBlock(let text, let variant, let maxHeight, let label):
            NCodeBlock(text: text, variant: variant, maxHeight: maxHeight, label: label)
        case .codeView(let source, let language, let lineNumbers, let copy, let maxHeight):
            NCodeView(
                source: source, language: language, lineNumbers: lineNumbers, copy: copy, maxHeight: maxHeight)
        case .patchView(let patch, let lines, let note, let label):
            NPatchView(patch: patch, lines: lines, note: note, label: label)
        case .findBar(let props):
            props.view
        case .floatingFindBar(let props):
            props.view
        case .peekPanel(let props):
            props.view
        case .formatToolbar(let props):
            props.view
        case .commitGraph(let props):
            props.view
        case .imageCanvas(let props):
            props.view
        case .mediaView(let props):
            props.view
        case .mediaCompare(let props):
            props.view
        case .markdownView(let props):
            props.view
        case .richEditorHost(let props):
            props.view
        case .markdownPreview(let props):
            props.view
        case .markdownEditor(let props):
            props.view
        case .codeEditor(let props):
            props.view
        case .completionList(let props):
            props.view
        case .mergeConnector(let props):
            props.view
        case .diffFrame(let props):
            props.view
        case .diffView(let props):
            props.view
        case .mergeFrame(let props):
            props.view
        case .mergeView(let props):
            props.view
        case .terminalScreen(let props):
            props.view
        case .terminalView(let props):
            props.view
        case .highlightText(let text, let ranges, let variant):
            NHighlightText(text: text, ranges: ranges, variant: variant)
        }
    }
}
