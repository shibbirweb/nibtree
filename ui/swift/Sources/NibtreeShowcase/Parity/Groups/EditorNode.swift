import NibtreeTokens
import NibtreeUI
import SwiftUI

/// The Editor group's components, resolved from a scenario node.
enum EditorNode: Sendable {
    case mergeStackFrame(MergeStackFrameProps, resultEnd: [ResolvedNode])
    case highlightText(text: String, ranges: [Range<Int>], variant: NHighlightTextVariant)
    case zoomBar(zoom: Double?, fitted: Double, disabled: Bool, fitTitle: String?, actualTitle: String?)
    case fontSample(FontSampleProps)
    case codeBlock(text: String, variant: NCodeBlock.Variant, maxHeight: NCodeHeight, label: String?)
    case codeView(
        source: String, language: NCodeView.Language, lineNumbers: Bool, copy: Bool, maxHeight: NCodeHeight)
    case patchView(patch: String, lines: [NPatchLine]?, note: String, label: String)
    case findBar(FindBarProps)
    case floatingFindBar(FloatingFindBarProps)
    case peekPanel(PeekPanelProps)
    case formatToolbar(FormatToolbarProps)
    case commitGraph(CommitGraphProps)
    case imageCanvas(ImageCanvasProps)
    case mediaView(MediaViewProps)
    case mediaCompare(MediaCompareProps)
    case markdownView(MarkdownViewProps)
    case richEditorHost(RichEditorHostProps)
    case markdownPreview(MarkdownPreviewProps)
    case markdownEditor(MarkdownEditorProps)
    case codeEditor(CodeEditorProps)
    case mergeConnector(MergeConnectorProps)

    struct FontSampleProps: Sendable {
        let lines: [NSampleLine]
        let label: String
        let variant: NFontSample.Variant
        let fontFamily: String?
        let fontSize, letterSpacing, lineHeight: Double?
        let fontWeight, boldWeight: Int?
        let ligatures: Bool
    }

    struct MergeStackFrameProps: Sendable {
        let label: String
        let labels: NMergeLabels
        let fileName: String
        let topHeight, ratio: Double
    }

    init?(_ node: ScenarioNode) {
        switch node.component {
        case "MergeStackFrame":
            let labels = node.object("labels")
            self = .mergeStackFrame(
                MergeStackFrameProps(
                    label: node.string("label") ?? "",
                    labels: NMergeLabels(
                        left: labels?["left"] ?? "Yours", result: labels?["result"] ?? "Result",
                        right: labels?["right"] ?? "Theirs"),
                    fileName: node.string("fileName") ?? "", topHeight: node.number("topHeight") ?? 0,
                    ratio: node.number("ratio") ?? 0.5),
                resultEnd: ResolvedNode.list(node.slots?["resultEnd"]))
        case "ZoomBar":
            self = .zoomBar(
                zoom: node.number("zoom"), fitted: node.number("fitted") ?? 1, disabled: node.flag("disabled"),
                fitTitle: node.string("fitTitle"), actualTitle: node.string("actualTitle"))
        case "FontSample":
            self = .fontSample(
                FontSampleProps(
                    lines: (node.list("lines") ?? []).map(Self.sampleLine), label: node.string("label") ?? "",
                    variant: node.string("variant").flatMap(NFontSample.Variant.init) ?? .editor,
                    fontFamily: node.string("fontFamily"), fontSize: node.number("fontSize"),
                    letterSpacing: node.number("letterSpacing"), lineHeight: node.number("lineHeight"),
                    fontWeight: node.number("fontWeight").map { Int($0) },
                    boldWeight: node.number("boldWeight").map { Int($0) },
                    ligatures: node.flag("ligatures", default: true)))
        case "CodeBlock":
            self = .codeBlock(
                text: node.string("text") ?? "",
                variant: node.string("variant").flatMap(NCodeBlock.Variant.init) ?? .output,
                maxHeight: node.string("maxHeight").flatMap(NCodeHeight.init(rawValue:)) ?? .none,
                label: node.string("label"))
        case "CodeView":
            // A list of lines, when the code is too long for one line of JSON.
            let lines = (node.list("source") ?? []).compactMap(\.text)
            self = .codeView(
                source: node.string("source") ?? lines.joined(separator: "\n"),
                language: node.string("language").flatMap(NCodeView.Language.init) ?? .plain,
                lineNumbers: node.flag("lineNumbers", default: true), copy: node.flag("copy", default: true),
                maxHeight: node.string("maxHeight").flatMap(NCodeHeight.init(rawValue:)) ?? .large)
        case "PatchView":
            // A list of lines, when the patch is too long for one line of JSON.
            let texts = (node.list("patch") ?? []).compactMap(\.text)
            self = .patchView(
                patch: node.string("patch") ?? texts.joined(separator: "\n"),
                lines: node.list("lines").map { $0.map(Self.patchLine) }, note: node.string("note") ?? "",
                label: node.string("label") ?? "")
        case "FindBar":
            self = .findBar(
                FindBarProps(
                    query: node.string("query") ?? "", replacement: node.string("replacement") ?? "",
                    options: FindBarProps.options(node.record("options")), showReplace: node.flag("showReplace"),
                    editable: node.flag("editable", default: true), current: Int(node.number("current") ?? 0),
                    total: Int(node.number("total") ?? 0), counter: node.string("counter"),
                    active: node.props?["active"]?.flag, problem: node.string("problem"),
                    label: node.string("label") ?? "Find in file",
                    titles: FindBarProps.titles(node.object("titles")),
                    toggleTitles: FindBarProps.toggleTitles(node.object("toggleTitles")),
                    selectAll: node.flag("selectAll"), exclude: node.flag("exclude")))
        case "FloatingFindBar":
            self = .floatingFindBar(
                FloatingFindBarProps(
                    query: node.string("query") ?? "", options: FindBarProps.options(node.record("options")),
                    counter: node.string("counter") ?? "", problem: node.flag("problem"),
                    label: node.string("label") ?? "Find",
                    titles: FloatingFindBarProps.titles(node.object("titles")),
                    toggleTitles: FindBarProps.toggleTitles(node.object("toggleTitles"))))
        case "PeekPanel":
            self = .peekPanel(
                PeekPanelProps(
                    label: node.string("label") ?? "", title: node.string("title") ?? "",
                    detail: node.string("detail"),
                    tone: node.string("tone").flatMap(NPeekPanelTone.init(rawValue:)) ?? .neutral,
                    height: node.string("height").flatMap(NPeekPanelHeight.init(rawValue:)) ?? .large,
                    actions: ResolvedNode.list(node.slots?["actions"]), children: ResolvedNode.list(node.children)))
        case "FormatToolbar":
            self = .formatToolbar(
                FormatToolbarProps(
                    items: FormatToolbarProps.tools(node.list("items")), label: node.string("label") ?? ""))
        case "CommitGraph":
            self = .commitGraph(
                CommitGraphProps(
                    row: CommitGraphProps.row(node.record("row")), laneCount: Int(node.number("laneCount") ?? 1),
                    rowHeight: node.string("rowHeight").flatMap(NRowHeight.init(rawValue:)) ?? .relaxed,
                    head: node.flag("head"), merge: node.flag("merge"), nodeOnly: node.flag("nodeOnly")))
        case "ImageCanvas":
            // A list of pieces, as an image is too long for one line of JSON.
            let pieces = (node.list("src") ?? []).compactMap(\.text)
            self = .imageCanvas(
                ImageCanvasProps(
                    src: node.string("src") ?? pieces.joined(), alt: node.string("alt") ?? "",
                    scale: node.number("scale")))
        case "MediaView":
            // The image's pieces, as in an ImageCanvas.
            let pieces = (node.list("src") ?? []).compactMap(\.text)
            self = .mediaView(
                MediaViewProps(
                    kind: node.string("kind").flatMap(NMediaKind.init(rawValue:)) ?? .binary,
                    src: node.string("src") ?? pieces.joined(), name: node.string("name") ?? "",
                    info: node.string("info") ?? "", message: node.string("message") ?? "",
                    zoom: node.number("zoom"), actions: ResolvedNode.list(node.slots?["actions"])))
        case "MediaCompare":
            self = .mediaCompare(
                MediaCompareProps(sides: MediaCompareProps.sides(node.list("sides")), zoom: node.number("zoom")))
        case "MarkdownView":
            // A list of lines, when the text is too long for one line of JSON.
            let texts = (node.list("source") ?? []).compactMap(\.text)
            self = .markdownView(
                MarkdownViewProps(
                    source: node.string("source") ?? texts.joined(separator: "\n"),
                    label: node.string("label") ?? "",
                    variant: node.string("variant").flatMap(NMarkdownView.Variant.init) ?? .document))
        case "RichEditorHost":
            // A list of pieces, when the document is too long for one line of JSON.
            let pieces = (node.list("html") ?? []).compactMap(\.text)
            self = .richEditorHost(
                RichEditorHostProps(
                    label: node.string("label") ?? "", status: node.string("status") ?? "",
                    notice: node.string("notice") ?? "",
                    variant: node.string("variant").flatMap(NRichEditorHostVariant.init(rawValue:)) ?? .editor,
                    html: node.string("html") ?? pieces.joined()))
        case "MarkdownPreview":
            // A list of lines, as in a MarkdownView.
            let texts = (node.list("source") ?? []).compactMap(\.text)
            self = .markdownPreview(
                MarkdownPreviewProps(
                    label: node.string("label") ?? "", source: texts.joined(separator: "\n"),
                    docVersion: Int(node.number("docVersion") ?? 0),
                    initialLine: Int(node.number("initialLine") ?? 0), visible: node.flag("visible"),
                    syncScroll: node.flag("syncScroll"), highlighting: node.flag("highlighting")))
        case "MarkdownEditor":
            // A list of lines, as in a MarkdownView.
            let texts = (node.list("source") ?? []).compactMap(\.text)
            self = .markdownEditor(
                MarkdownEditorProps(
                    label: node.string("label") ?? "", source: texts.joined(separator: "\n"),
                    docVersion: Int(node.number("docVersion") ?? 0),
                    initialScroll: node.number("initialScroll") ?? 0))
        case "CodeEditor":
            // A list of lines, as in a CodeView.
            let lines = (node.list("value") ?? []).compactMap(\.text)
            self = .codeEditor(
                CodeEditorProps(
                    value: node.string("value") ?? lines.joined(separator: "\n"),
                    language: node.string("language").flatMap(NCodeLanguage.init(rawValue:)) ?? .plain,
                    readOnly: node.flag("readOnly"), lineNumbers: node.flag("lineNumbers", default: true),
                    wrap: node.flag("wrap"),
                    height: node.string("height").flatMap(NViewHeight.init(rawValue:)) ?? .fill,
                    label: node.string("label") ?? ""))
        case "MergeConnector":
            self = .mergeConnector(
                MergeConnectorProps(
                    ribbons: MergeConnectorProps.ribbons(node.list("ribbons")),
                    side: node.string("side").flatMap(NConnectorSide.init(rawValue:)) ?? .left,
                    applyTitle: node.string("applyTitle"), revertTitle: node.string("revertTitle"),
                    colors: node.string("colors").flatMap(NConnectorColors.init(rawValue:)) ?? .kinds,
                    apply: node.flag("apply"), ignore: node.flag("ignore"), revert: node.flag("revert")))
        case "HighlightText":
            // The web's [start, end] pairs; a backwards pair matches nothing, as on the web.
            let ranges = (node.list("ranges") ?? []).compactMap { pair -> Range<Int>? in
                guard case .list(let ends) = pair, ends.count == 2, let start = ends[0].numberValue,
                    let end = ends[1].numberValue
                else {
                    return nil
                }
                return Int(start)..<Int(max(start, end))
            }
            self = .highlightText(
                text: node.string("text") ?? "", ranges: ranges,
                variant: node.string("variant").flatMap(NHighlightTextVariant.init) ?? .strong)
        default:
            return nil
        }
    }
}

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
        case .mergeConnector(let props):
            props.view
        case .highlightText(let text, let ranges, let variant):
            NHighlightText(text: text, ranges: ranges, variant: variant)
        }
    }
}
