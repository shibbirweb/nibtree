/// The source editor beside a Markdown preview, as far as the preview needs it: ui/web's `view` with what
/// markdown/editorScroll.ts reads of it. Lines are 0-based and may be between two: 12.5 is halfway through line 13.
@MainActor
public protocol NMarkdownSourceView: AnyObject {
    /// The line at the top of the editor.
    var topLine: Double { get }
    /// The editor is scrolled to its end; false when all of its text fits.
    var isAtEnd: Bool { get }
    /// Called each time the editor scrolls, by the reader or not. The preview sets it while it scrolls along.
    var onscroll: (@MainActor () -> Void)? { get set }

    func scroll(toLine line: Double)
    func scrollToEnd()
}

/// The preview's side of the sync.
@MainActor
protocol NMarkdownScrolledPage: AnyObject {
    /// The page is scrolled to its end.
    var isAtEnd: Bool { get }
    /// The line at the top of the page.
    var topLine: Double { get }

    func show(line: Double)
    func showEnd()
}

/// The preview and its source editor scroll together: a port of ui/web's markdown/previewScrollSync.ts. The side the
/// reader scrolls leads for a moment, so the other side's own scrolling never echoes back.
@MainActor
final class NMarkdownScrollSync {
    enum Side {
        case editor, preview
    }

    private static let moment = Duration.milliseconds(150)

    weak var page: (any NMarkdownScrolledPage)?
    private(set) weak var editor: (any NMarkdownSourceView)?
    private var leader: (side: Side, until: ContinuousClock.Instant)?

    private func leads(_ side: Side, now: ContinuousClock.Instant) -> Bool {
        leader.map { $0.side == side && now < $0.until } ?? false
    }

    /// The reader is scrolling the preview right now.
    var previewLeads: Bool { leads(.preview, now: .now) }

    @discardableResult
    func lead(_ side: Side, now: ContinuousClock.Instant = .now) -> Bool {
        if leads(side == .editor ? .preview : .editor, now: now) {
            return false
        }
        leader = (side, now + Self.moment)
        return true
    }

    /// Hears `next` from now on, and the editor before no more; nil for none.
    func listen(to next: (any NMarkdownSourceView)?) {
        guard next !== editor else {
            return
        }
        editor?.onscroll = nil
        editor = next
        next?.onscroll = { [weak self] in self?.editorScrolled() }
    }

    /// Puts the preview at the top line of `view`, or at its end.
    func follow(_ view: any NMarkdownSourceView) {
        lead(.editor)
        if view.isAtEnd {
            page?.showEnd()
        } else {
            page?.show(line: view.topLine)
        }
    }

    private func editorScrolled() {
        if let editor, lead(.editor) {
            follow(editor)
        }
    }

    func previewScrolled() {
        guard let editor, let page, lead(.preview) else {
            return
        }
        if page.isAtEnd {
            editor.scrollToEnd()
        } else {
            editor.scroll(toLine: page.topLine)
        }
    }
}
