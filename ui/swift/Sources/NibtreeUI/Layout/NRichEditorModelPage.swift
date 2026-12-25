import AppKit
import SwiftUI

/// The editor's page: its images and diagrams, where everything is on it, and what a key or a link does.
extension NRichEditorModel {
    func rebuild() {
        guard let props else {
            return
        }
        page = boxes.page(
            draft.document,
            media: NMarkdownMedia(
                context: props.linkContext(), files: loader.files, diagrams: loader.diagrams))
        loader.want(files: page.files, diagrams: page.diagrams)
        measured = nil
        loadNear()
    }

    /// Something loaded that the page can show.
    func rebuildSoon() {
        guard !isRebuilding else {
            return
        }
        isRebuilding = true
        Task { [weak self] in
            self?.isRebuilding = false
            self?.rebuild()
            self?.mark()
        }
    }

    /// The selection as the page draws it.
    func mark() {
        marks = geometry?.marks(draft.selection) ?? NMarkdownMarks()
        refresh?()
    }

    /// Where everything is, at the page's last width.
    var geometry: NRichGeometry? {
        guard let width = place.width else {
            return nil
        }
        let sheet = page.sheet(width: width, turned: [])
        if let measured, measured.sheet === sheet {
            return measured.geometry
        }
        let geometry = NRichGeometry(sheet: sheet, document: draft.document, blocks: boxes.blocks)
        geometry.shifts = shifts
        measured = (sheet, geometry)
        return geometry
    }

    /// Scrolls a wide block. Whether there is one at `point` that moved.
    func shift(at point: CGPoint, by distance: CGFloat) -> Bool {
        guard let geometry, let wide = geometry.wide(at: point) else {
            return false
        }
        let before = geometry.shifts[wide.id] ?? 0
        let next = min(max(0, before + distance), wide.most)
        if next == before {
            return false
        }
        geometry.shifts[wide.id] = next
        shifts = geometry.shifts
        mark()
        return true
    }

    /// Loads the images and draws the diagrams within a screen of what is in view.
    func loadNear() {
        guard let props, let geometry, !geometry.sheet.pending.isEmpty else {
            return
        }
        let seen = control.room?.seen ?? NMarkdownNeeds.band
        let near = (control.top - seen)...(control.top + 2 * seen)
        for pending in geometry.sheet.pending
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

    // MARK: Keys and links

    /// Hands the app a key; true when it used it. A key can come from the page and from the editor: it is asked once.
    func key(_ event: NSEvent) -> Bool {
        guard marked == nil, let onkeydown = props?.onkeydown, asked != event.timestamp else {
            return false
        }
        asked = event.timestamp
        return onkeydown(event)
    }

    /// Cmd+click on a link. One to a heading of the file itself does nothing, as on the web.
    func follow(_ link: Int) {
        guard let props else {
            return
        }
        let target = NMarkdownTargets.link(page.links[link], props.linkContext())
        if case .anchor = target {
            return
        }
        props.onlink(target)
    }

    /// A click under the words puts the caret at their end.
    func clicked(_ event: NSEvent) {
        guard isEditable, let surface, surface.window === event.window,
            surface.convert(event.locationInWindow, from: nil).y > surface.bounds.maxY
        else {
            return
        }
        surface.window?.makeFirstResponder(surface)
        select(NRichSelection(draft.all.head))
    }

    /// The keyboard goes to the words, or to the page of a file that is only shown.
    func focus() {
        if !isEditable {
            control.focus()
        } else if let surface, let window = surface.window {
            window.makeFirstResponder(surface)
        } else {
            wantsKeyboard = true
        }
    }
}
