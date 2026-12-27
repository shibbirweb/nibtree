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
    case completionList(CompletionListProps)
    case mergeConnector(MergeConnectorProps)
    case diffFrame(DiffFrameProps)
    case diffView(DiffViewProps)
    case mergeFrame(MergeFrameProps)
    case mergeView(MergeViewProps)
    case terminalScreen(TerminalScreenProps)
    case terminalView(TerminalViewProps)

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
        case "CompletionList":
            self = .completionList(
                CompletionListProps(
                    items: CompletionListProps.items(node.list("items")), selected: Int(node.number("selected") ?? 0),
                    label: node.string("label") ?? "Completions"))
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
        case "DiffFrame":
            let names = node.object("sideLabels")
            self = .diffFrame(
                DiffFrameProps(
                    layout: node.string("layout").flatMap(NDiffFrameLayout.init(rawValue:)) ?? .split,
                    label: node.string("label") ?? "",
                    sideLabels: names.map {
                        NDiffSideLabels(original: $0["original"] ?? "", modified: $0["modified"] ?? "")
                    },
                    ribbons: node.list("ribbons").map { MergeConnectorProps.ribbons($0) },
                    applySide: node.string("applySide").flatMap(NConnectorSide.init(rawValue:)) ?? .left,
                    applyTitle: node.string("applyTitle"), revertTitle: node.string("revertTitle"),
                    colors: node.string("colors").flatMap(NConnectorColors.init(rawValue:)) ?? .kinds,
                    ruler: node.flag("ruler"), ratio: node.number("ratio") ?? 0.5, apply: node.flag("apply"),
                    revert: node.flag("revert"), slots: DiffFrameProps.Slots(node)))
        case "DiffView":
            // Lists of lines, as in a CodeEditor.
            let old = (node.list("original") ?? []).compactMap(\.text)
            let new = (node.list("modified") ?? []).compactMap(\.text)
            let names = node.object("sideLabels")
            self = .diffView(
                DiffViewProps(
                    original: node.string("original") ?? old.joined(separator: "\n"),
                    modified: node.string("modified") ?? new.joined(separator: "\n"),
                    layout: node.string("layout").flatMap(NDiffViewLayout.init(rawValue:)) ?? .split,
                    language: node.string("language").flatMap(NCodeLanguage.init(rawValue:)) ?? .plain,
                    height: node.string("height").flatMap(NViewHeight.init(rawValue:)) ?? .fill,
                    label: node.string("label") ?? "",
                    sideLabels: names.map {
                        NDiffSideLabels(original: $0["original"] ?? "", modified: $0["modified"] ?? "")
                    }, ratio: node.number("ratio") ?? 0.5))
        case "MergeFrame":
            let titles = node.object("applyTitles")
            self = .mergeFrame(
                MergeFrameProps(
                    label: node.string("label") ?? "", labels: MergeFrameProps.labels(node.object("labels")),
                    fileName: node.string("fileName") ?? "",
                    height: node.string("height").flatMap(NViewHeight.init(rawValue:)) ?? .fill,
                    leftRibbons: MergeConnectorProps.ribbons(node.list("leftRibbons")),
                    rightRibbons: MergeConnectorProps.ribbons(node.list("rightRibbons")),
                    apply: node.flag("apply"), ignore: node.flag("ignore"), revert: node.flag("revert"),
                    applyTitles: titles.map { NMergeSides(left: $0["left"] ?? "", right: $0["right"] ?? "") },
                    revertTitle: node.string("revertTitle"),
                    actionSides: MergeFrameProps.sides(node.list("actionSides")),
                    colors: MergeFrameProps.colors(node.object("colors")),
                    split: NThreeSplit.read(node.list("split")?.compactMap(\.numberValue)),
                    left: ResolvedNode.list(node.slots?["left"]), result: ResolvedNode.list(node.slots?["result"]),
                    right: ResolvedNode.list(node.slots?["right"])))
        case "MergeView":
            self = .mergeView(
                MergeViewProps(
                    left: Self.text(node, "left"), result: Self.text(node, "result"),
                    right: Self.text(node, "right"), chunks: MergeViewProps.chunks(node.list("chunks")),
                    labels: MergeFrameProps.labels(node.object("labels")), fileName: node.string("fileName") ?? "",
                    language: node.string("language").flatMap(NCodeLanguage.init(rawValue:)) ?? .plain,
                    height: node.string("height").flatMap(NViewHeight.init(rawValue:)) ?? .fill,
                    label: node.string("label") ?? "", apply: node.flag("apply"), ignore: node.flag("ignore")))
        case "TerminalScreen":
            self = .terminalScreen(
                TerminalScreenProps(
                    id: node.string("id"),
                    height: node.string("height").flatMap(NViewHeight.init(rawValue:)) ?? .fill,
                    hidden: node.flag("hidden"),
                    status: node.string("status").flatMap(NTerminalScreenStatus.init(rawValue:)) ?? .ready,
                    message: node.string("message") ?? "", detail: node.string("detail") ?? "",
                    ligatures: node.flag("ligatures"), dropTarget: node.flag("dropTarget"),
                    bell: Int(node.number("bell") ?? 0), retry: node.flag("retry"),
                    children: ResolvedNode.list(node.children)))
        case "TerminalView":
            self = .terminalView(
                TerminalViewProps(
                    output: Self.text(node, "output"), label: node.string("label") ?? "",
                    height: node.string("height").flatMap(NViewHeight.init(rawValue:)) ?? .fill,
                    status: node.string("status").flatMap(NTerminalScreenStatus.init(rawValue:)) ?? .ready,
                    message: node.string("message") ?? "", detail: node.string("detail") ?? "",
                    textSize: node.string("textSize").flatMap(NTerminalTextSize.init(rawValue:)) ?? .code,
                    ligatures: node.flag("ligatures"), dropTarget: node.flag("dropTarget"),
                    bell: Int(node.number("bell") ?? 0), retry: node.flag("retry"),
                    children: ResolvedNode.list(node.children)))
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
