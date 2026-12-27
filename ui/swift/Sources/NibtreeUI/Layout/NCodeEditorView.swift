import AppKit
import NibtreeCode
import SwiftUI

/// The props of an editor's last body that its view needs.
struct NCodeEditorProps {
    let value: String
    let language: NCodeLanguage
    let readOnly: Bool
    let lineNumbers: Bool
    let wrap: Bool
    let label: String
    let extensions: [NCodeEditorExtension]
    /// Nil when nobody asks for the text with each edit.
    let onedit: (@MainActor (String) -> Void)?
}

/// The live editor: a macOS text view in a scroll view, beside its line numbers.
struct NCodeEditorMount: NSViewRepresentable {
    let props: NCodeEditorProps
    let height: CGFloat?
    let takesKeyboard: Bool

    func makeNSView(context: Context) -> NCodeEditorView {
        let view = NCodeEditorView(props: props, palette: context.environment.nibtreePalette)
        view.wantsKeyboard = takesKeyboard
        view.growsWithCode = height == nil
        return view
    }

    func updateNSView(_ view: NCodeEditorView, context: Context) {
        view.growsWithCode = height == nil
        view.show(props, palette: context.environment.nibtreePalette)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NCodeEditorView, context: Context) -> CGSize? {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let height = height ?? proposal.height.flatMap { $0.isFinite ? $0 : nil }
        if let width, let height {
            return CGSize(width: width, height: height)
        }
        // Lays out all of the code, so only when it is asked for.
        let content = nsView.contentSize
        return CGSize(width: width ?? content.width, height: height ?? content.height)
    }

    static func dismantleNSView(_ view: NCodeEditorView, coordinator: ()) {
        view.close()
    }
}

final class NCodeEditorView: NSView {
    let text: NCodeEditorText
    var wantsKeyboard = false
    /// Its height may come from its code, so SwiftUI must hear when that changes.
    var growsWithCode = false

    /// The view moved over the code.
    var onscroll: (@MainActor () -> Void)?

    private let scroll = NSScrollView()
    private let numbers: NCodeEditorNumbers
    private var props: NCodeEditorProps
    private var palette: Palette?
    private var told = CGSize.zero
    private var cleanups: [@MainActor () -> Void]?
    /// The line to put at the top once the editor has a size.
    private var wantedTop: Double?
    var wantsMiddle = false
    /// The line at the top when the editor left its window.
    private var lastTop: Double?
    /// The start of the line at the top and how much of it is out of view, while another view changes the text.
    private var held: (place: Int, part: Double, isAtEnd: Bool)?

    /// `store` is a text that is there already, which others may show too; without one it is the props' value.
    init(props: NCodeEditorProps, palette: Palette, store: NCodeEditorStore? = nil) {
        self.props = props
        text = NCodeEditorText(store: store ?? NCodeEditorStore())
        numbers = NCodeEditorNumbers(text: text)
        super.init(frame: .zero)
        scroll.borderType = .noBorder
        scroll.drawsBackground = true
        scroll.autohidesScrollers = true
        scroll.hasVerticalScroller = true
        // A bar that takes room, as with a mouse, comes while the text is sized, which then ends too small to scroll.
        scroll.scrollerStyle = .overlay
        scroll.automaticallyAdjustsContentInsets = false
        scroll.documentView = text
        scroll.contentView.postsBoundsChangedNotifications = true
        addSubview(scroll)
        addSubview(numbers)
        NotificationCenter.default.addObserver(
            self, selector: #selector(scrolled), name: NSView.boundsDidChangeNotification, object: scroll.contentView)
        text.onredraw = { [weak self] in self?.numbers.needsDisplay = true }
        text.onresize = { [weak self] in self?.resized() }
        text.onhold = { [weak self] in self?.hold() }
        text.onrelease = { [weak self] in self?.letGo($0, followsEnd: $1) }
        self.palette = palette
        text.paint(palette)
        text.language = props.language
        if store == nil {
            text.load(props.value)
        }
        show(props, palette: palette)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a nib")
    }

    override var isFlipped: Bool { true }

    /// The code with its padding and its line numbers.
    var contentSize: CGSize { CGSize(width: gutter + text.codeSize.width, height: text.codeSize.height) }

    private var gutter: CGFloat { props.lineNumbers ? NCodeEditorLook.gutter(lines: text.lineCount) : 0 }

    // MARK: Props

    func show(_ next: NCodeEditorProps, palette: Palette) {
        let last = props
        props = next
        text.onedit = next.onedit
        // Text set from outside, such as a reload. What was typed here comes back as it is.
        if next.value != last.value {
            text.replace(with: next.value)
        }
        text.isEditable = !next.readOnly
        text.wraps = next.wrap
        text.language = next.language
        text.setAccessibilityLabel(next.label)
        scroll.hasHorizontalScroller = !next.wrap
        numbers.isHidden = !next.lineNumbers
        if palette != self.palette {
            self.palette = palette
            text.paint(palette)
        }
        if palette != numbers.palette {
            numbers.palette = palette
            scroll.backgroundColor = NSColor(cgColor: palette.cgColor(.editorBg)) ?? .textBackgroundColor
        }
        needsLayout = true
    }

    private func resized() {
        needsLayout = true
        if growsWithCode, contentSize != told {
            told = contentSize
            invalidateIntrinsicContentSize()
        }
    }

    // MARK: Layout

    override func layout() {
        super.layout()
        let gutter = min(gutter, bounds.width)
        numbers.frame = CGRect(x: 0, y: 0, width: gutter, height: bounds.height)
        let room = CGRect(x: gutter, y: 0, width: bounds.width - gutter, height: bounds.height)
        if scroll.frame != room {
            scroll.frame = room
        }
        text.fill(scroll.contentSize)
        numbers.needsDisplay = true
        if let wantedTop, bounds.height > 0 {
            self.wantedTop = nil
            show(line: wantedTop)
        }
    }

    @objc private func scrolled() {
        numbers.needsDisplay = true
        onscroll?()
    }

    // MARK: The place

    /// The line at the top, counted from 0, also a part of one. Out of a window it is the last one; nil when the editor
    /// never had a size.
    var topLine: Double? {
        guard window != nil, bounds.height > 0, wantedTop == nil else {
            return wantedTop ?? lastTop
        }
        let top = scroll.contentView.bounds.minY
        guard let line = text.lines(from: top, to: top + 1).first, line.box.height > 0 else {
            return 0
        }
        return Double(line.number - 1) + Double(min(1, max(0, (top - line.box.minY) / line.box.height)))
    }

    /// Scrolls until this line is at the top, now or when the editor is laid out.
    func show(top line: Double) {
        wantedTop = line
        needsLayout = true
        if window != nil {
            layoutSubtreeIfNeeded()
        }
    }

    private func show(line: Double) {
        let whole = min(max(0, Int(line)), text.lineCount - 1)
        // The layout manager only guesses where a line is while the ones above are not laid out.
        text.layOut(through: whole)
        let box = text.lineBox(whole)
        let above = wantsMiddle ? (scroll.contentView.bounds.height - box.height) / 2 : 0
        wantsMiddle = false
        let top = line <= 0 ? 0 : box.minY + CGFloat(line - Double(whole)) * box.height - above
        let most = max(0, text.frame.height - scroll.contentView.bounds.height)
        let left = scroll.contentView.bounds.minX
        scroll.contentView.scroll(to: CGPoint(x: left, y: min(most, max(0, top))))
        scroll.reflectScrolledClipView(scroll.contentView)
    }

    /// The end of the code is in view.
    var isAtEnd: Bool {
        window != nil && bounds.height > 0
            && scroll.contentView.bounds.maxY >= text.frame.height - 4
    }

    func showEnd() {
        show(top: Double(text.lineCount))
    }

    private func hold() {
        held = topLine.map { top in
            let line = min(max(0, Int(top)), text.lineCount - 1)
            return (text.starts[line], top - Double(line), isAtEnd)
        }
    }

    /// Another view changed the text: what was at the top is there again.
    private func letGo(_ swaps: [NCodeSwap], followsEnd: Bool) {
        guard let held else {
            return
        }
        self.held = nil
        if followsEnd, held.isAtEnd {
            showEnd()
            return
        }
        let next = Double(text.line(at: NCodeSwap.moved(held.place, by: swaps))) + held.part
        if abs((topLine ?? 0) - next) > 0.01 {
            show(top: next)
        }
    }

    /// Takes the keyboard, once it is in a window.
    func takeKeyboard() {
        wantsKeyboard = true
        settle()
    }

    // MARK: Being on screen

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if newWindow == nil, window != nil {
            lastTop = topLine
        }
    }

    /// The app's extensions and the keyboard wait for a later turn of the main queue: they may change state, which a
    /// view update under way must not do.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else {
            return
        }
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.settle() }
        }
    }

    private func settle() {
        guard let window else {
            return
        }
        if cleanups == nil {
            cleanups = props.extensions.compactMap { $0.onready(text) }
        }
        if wantsKeyboard {
            wantsKeyboard = false
            window.makeFirstResponder(text)
        }
    }

    /// The editor is gone: the extensions' cleanups run on a later turn.
    func close() {
        text.onedit = nil
        guard let cleanups, !cleanups.isEmpty else {
            return
        }
        self.cleanups = []
        Task { @MainActor in
            cleanups.forEach { $0() }
        }
    }
}
