import Foundation
import SwiftUI

/// The props of a preview's last body.
struct NMarkdownPreviewProps {
    let docVersion: Int
    let getSource: () -> String
    let view: (any NMarkdownSourceView)?
    let visible, syncScroll: Bool
    let initialLine: Int
    let highlighting: Bool
    let loadParser: (String) -> NCodeParser?
    let linkContext: () -> NLinkContext
    let loadImage: @MainActor (String) async throws -> String
    let isDark: () -> Bool
    let onlink: (NLinkTarget) -> Void
    let onleave: ((Double) -> Void)?
}

/// What a preview shows and when it is rendered: MarkdownPreview.svelte's script with markdown/previewDom.ts. The
/// first render is part of the first body, so nothing flashes; an edit waits for a pause in typing, a longer one when
/// the last render was slow.
@MainActor
final class NMarkdownPreviewModel: NMarkdownScrolledPage {
    private static let pauses = (least: Duration.milliseconds(150), most: Duration.seconds(1))
    private static let frame = Duration.milliseconds(17)
    /// How many frames a new page may take to be laid out.
    private static let frames = 30
    /// The space over a heading a link scrolls to.
    private static let headroom: CGFloat = 8

    let control = NRichEditorHostControl()
    let place = NMarkdownPlace()
    private(set) var page = NMarkdownPage(nodes: [])
    /// One more for each new `page`.
    private(set) var version = 0
    /// Draws the view again.
    var refresh: (() -> Void)?

    private let sync = NMarkdownScrollSync()
    private let highlighter = NMarkdownHighlighter()
    private var props: NMarkdownPreviewProps?
    private var renderedVersion: Int?
    private var lastRender = Duration.zero
    private var lineCount = 1
    private var isPlaced = false
    private var pause: Task<Void, Never>?
    private var layout: Task<Void, Never>?
    /// The page before its images, kept only while it has some.
    private var nodes: [NHTMLNode] = []
    private let loader = NMarkdownMediaLoader()
    private var isRebuilding = false
    private var map: (sheet: NMarkdownSheet, height: CGFloat, map: NMarkdownLineMap)?

    init() {
        sync.page = self
        loader.onload = { [weak self] in self?.rebuild() }
    }

    // MARK: Rendering

    /// The page to show for `props`, which every body hands over.
    func page(for props: NMarkdownPreviewProps) -> NMarkdownPage {
        self.props = props
        if highlighter.turn(on: props.highlighting) {
            renderedVersion = nil
        }
        if props.visible, renderedVersion == nil {
            render(props)
        }
        return page
    }

    /// The text changed, or the preview is on screen again.
    func edited() {
        guard let props, props.visible, props.docVersion != renderedVersion else {
            return
        }
        pause?.cancel()
        let wait = min(max(lastRender * 2, Self.pauses.least), Self.pauses.most)
        pause = Task { [weak self] in
            try? await Task.sleep(for: wait)
            if !Task.isCancelled {
                self?.renderAgain()
            }
        }
    }

    private func renderAgain() {
        if let props, props.visible {
            render(props)
            refresh?()
        }
    }

    private func render(_ props: NMarkdownPreviewProps) {
        pause?.cancel()
        lastRender = ContinuousClock().measure {
            let segments = NMarkdownSegments(props.getSource()) { code, language in
                highlighter.html(code, language: language, loadParser: props.loadParser)
            }
            highlighter.sweep()
            lineCount = segments.lineCount
            build(segments.nodes, props)
        }
        renderedVersion = props.docVersion
        followLayout()
    }

    private func build(_ nodes: [NHTMLNode], _ props: NMarkdownPreviewProps) {
        page = NMarkdownPage(
            nodes: nodes,
            media: NMarkdownMedia(
                context: props.linkContext(), files: loader.files, diagrams: loader.diagrams))
        version += 1
        loader.want(files: page.files, diagrams: page.diagrams)
        self.nodes = page.files.isEmpty && page.diagrams.isEmpty ? [] : nodes
    }

    // MARK: Places

    /// The page as it was last laid out, or will be at the same width.
    private var sheet: NMarkdownSheet? {
        place.width.map { page.sheet(width: $0, turned: place.turned) }
    }

    private var lines: NMarkdownLineMap? {
        guard let sheet else {
            return nil
        }
        let height = max(sheet.size.height, control.room?.seen ?? 0)
        if let map, map.sheet === sheet, map.height == height {
            return map.map
        }
        let made = NMarkdownLineMap(anchors: sheet.anchors, lineCount: lineCount, height: height)
        map = (sheet, height, made)
        return made
    }

    var isAtEnd: Bool {
        guard let room = control.room else {
            return false
        }
        return room.page > room.seen && control.top >= room.page - room.seen - 1
    }

    var topLine: Double { lines?.line(offset: control.top) ?? 0 }

    func show(line: Double) {
        if let lines {
            control.scroll(to: lines.offset(line: line))
        }
    }

    func showEnd() {
        if let sheet {
            control.scroll(to: sheet.size.height)
        }
    }

    /// Shows a 0-based source line at the top of the page.
    func scroll(toLine line: Int) {
        sync.lead(.editor)
        show(line: Double(line))
    }

    /// Runs `laidOut` once the page on screen is the new one.
    private func followLayout() {
        layout?.cancel()
        layout = Task { [weak self] in
            for _ in 0..<Self.frames {
                try? await Task.sleep(for: Self.frame)
                guard !Task.isCancelled, let self else {
                    return
                }
                if self.place.width != nil {
                    self.laidOut()
                    return
                }
            }
        }
    }

    private func laidOut() {
        guard let props else {
            return
        }
        if !isPlaced {
            isPlaced = true
            if !props.syncScroll {
                scroll(toLine: props.initialLine)
            } else if let view = props.view {
                sync.follow(view)
            }
        } else if props.syncScroll, let view = props.view, !sync.previewLeads {
            // The edited part stays in view as blocks above it change height.
            sync.follow(view)
        }
        loadNear()
    }

    func scrolled() {
        if props?.syncScroll ?? false {
            sync.previewScrolled()
        }
        loadNear()
    }

    /// Hears the source editor while both scroll together.
    func listen() {
        sync.listen(to: props.flatMap { $0.syncScroll ? $0.view : nil })
    }

    /// The preview closes. It may come back with what it shows.
    func leave() {
        pause?.cancel()
        layout?.cancel()
        sync.listen(to: nil)
        if let props, !props.syncScroll, isPlaced {
            props.onleave?(topLine)
        }
    }

    // MARK: Links

    func follow(_ address: String) {
        guard let props else {
            return
        }
        let target = NMarkdownTargets.link(address, props.linkContext())
        guard case .anchor(let id) = target else {
            props.onlink(target)
            return
        }
        let names = sheet?.names ?? [:]
        if let top = NMarkdownTargets.ids(id).lazy.compactMap({ names[$0] }).first {
            control.scroll(to: max(0, top - Self.headroom), smooth: true)
        }
    }

    // MARK: Images and diagrams

    /// Loads what the page waits for within a screen of what is in view, so images far down are never read.
    private func loadNear() {
        guard let props, let sheet, !sheet.pending.isEmpty else {
            return
        }
        let seen = control.room?.seen ?? NMarkdownNeeds.band
        let near = (control.top - seen)...(control.top + 2 * seen)
        for pending in sheet.pending
        where pending.rect.maxY >= near.lowerBound && pending.rect.minY <= near.upperBound {
            switch pending.media {
            case .file(let filePath): loader.load(filePath, with: props.loadImage)
            case .diagram(let source): loader.draw(source, isDark: props.isDark)
            }
        }
    }

    /// The theme changed.
    func redrawDiagrams() {
        if let props {
            loader.redraw(isDark: props.isDark)
        }
    }

    /// The same text with what has loaded since, once for everything that comes in one turn.
    private func rebuild() {
        guard !isRebuilding else {
            return
        }
        isRebuilding = true
        Task { [weak self] in self?.rebuildNow() }
    }

    private func rebuildNow() {
        isRebuilding = false
        guard let props, !nodes.isEmpty else {
            return
        }
        build(nodes, props)
        refresh?()
        followLayout()
    }
}
