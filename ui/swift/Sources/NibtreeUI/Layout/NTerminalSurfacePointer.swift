import AppKit

/// The pointer over a live terminal: it selects, moves the slider, or goes to a program that listens to it.
extension NTerminalSurfaceView {
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas {
            removeTrackingArea(area)
        }
        addTrackingArea(
            NSTrackingArea(
                rect: .zero,
                options: [.mouseEnteredAndExited, .mouseMoved, .cursorUpdate, .activeInKeyWindow, .inVisibleRect],
                owner: self, userInfo: nil))
    }

    override func mouseEntered(with event: NSEvent) { point(true) }

    override func mouseExited(with event: NSEvent) { point(false) }

    private func point(_ isInside: Bool) {
        isPointed = isInside
        needsDisplay = true
    }

    override func cursorUpdate(with event: NSEvent) { showCursor(event) }

    override func mouseMoved(with event: NSEvent) {
        showCursor(event)
        if terminal.core.modes.mouse == .moves, moved(event) {
            report(.move, button: 0, event)
        }
    }

    private func showCursor(_ event: NSEvent) {
        let spot = convert(event.locationInWindow, from: nil)
        let isArrow = terminal.core.modes.mouse != .none || slider?.contains(spot) == true
        (isArrow ? NSCursor.arrow : NSCursor.iBeam).set()
    }

    private func cell(_ event: NSEvent) -> (column: Int, row: Int) {
        let spot = convert(event.locationInWindow, from: nil)
        let grid = terminal.core.grid
        let width = NTerminalPlan.cellWidth(advance: metrics.advance, columns: grid.columns)
        return (
            min(max(Int(spot.x / width), 0), grid.columns - 1),
            min(max(Int(spot.y / metrics.cellHeight), 0), grid.rows - 1)
        )
    }

    /// The nearest place between two cells.
    private func spot(_ event: NSEvent) -> NTerminalSpot {
        let point = convert(event.locationInWindow, from: nil)
        let grid = terminal.core.grid
        let width = NTerminalPlan.cellWidth(advance: metrics.advance, columns: grid.columns)
        return NTerminalSpot(
            line: grid.dropped + terminal.first + cell(event).row,
            column: min(max(Int((point.x / width).rounded()), 0), grid.columns))
    }

    /// Whether the pointer is over another cell than at the last report.
    private func moved(_ event: NSEvent) -> Bool {
        let cell = cell(event)
        return cell != lastCell
    }

    func report(_ kind: NTerminalPress.Kind, button: Int, _ event: NSEvent) {
        let cell = cell(event)
        lastCell = cell
        let press = NTerminalPress(
            kind: kind, button: button, modifiers: Self.modifiers(event.modifierFlags), column: cell.column,
            row: cell.row)
        if let text = press.text(terminal.core.modes) {
            terminal.oninput?(text)
        }
    }

    /// Shift keeps the pointer for selecting.
    private func isReported(_ event: NSEvent) -> Bool {
        terminal.core.modes.mouse != .none && !event.modifierFlags.contains(.shift)
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        let point = convert(event.locationInWindow, from: nil)
        if let slider, slider.contains(point) {
            grabbed = point.y - slider.minY
            needsDisplay = true
            return
        }
        if isReported(event) {
            reported = 0
            report(.down, button: 0, event)
            return
        }
        let spot = spot(event)
        clicks = event.clickCount
        if event.modifierFlags.contains(.shift), let selection = terminal.selection {
            terminal.select(NTerminalSelection(anchor: selection.anchor, head: spot))
            pressed = terminal.selection.map { NTerminalSelection(anchor: $0.anchor, head: $0.anchor) }
            return
        }
        pressed = piece(event)
        terminal.select(clicks > 1 ? pressed : nil)
    }

    /// What this many clicks select at the pointer.
    private func piece(_ event: NSEvent) -> NTerminalSelection {
        let spot = spot(event)
        switch clicks {
        case 1: return NTerminalSelection(anchor: spot, head: spot)
        case 2: return terminal.core.word(at: NTerminalSpot(line: spot.line, column: cell(event).column))
        default: return terminal.core.wholeLine(at: spot)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        if let grabbed {
            let grid = terminal.core.grid
            scroll(
                to: NTerminalPlan.first(
                    sliderTop: point.y - grabbed, rows: grid.rows, lines: grid.lines.count, height: bounds.height))
            return
        }
        if let reported {
            if moved(event) {
                report(.drag, button: reported, event)
            }
            return
        }
        guard let pressed else {
            return
        }
        if point.y < 0 || point.y > bounds.height {
            scroll(by: point.y < 0 ? -1 : 1)
        }
        terminal.select(pressed.joined(piece(event)))
    }

    override func mouseUp(with event: NSEvent) {
        if reported != nil {
            reported = nil
            report(.up, button: 0, event)
        }
        grabbed = nil
        pressed = nil
        needsDisplay = true
    }

    override func rightMouseDown(with event: NSEvent) {
        if isReported(event) {
            window?.makeFirstResponder(self)
            report(.down, button: 2, event)
        } else {
            super.rightMouseDown(with: event)
        }
    }

    override func rightMouseUp(with event: NSEvent) {
        if isReported(event) {
            report(.up, button: 2, event)
        } else {
            super.rightMouseUp(with: event)
        }
    }
}
