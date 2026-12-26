import AppKit

/// Where the caret goes when a text field gets the keyboard.
enum NInputStart: Equatable {
    /// The whole text selected, as in WebKit for a field reached with Tab or by a dialog that opens.
    case all
    case end
    /// The first UTF-16 units selected: a file's name up to its extension.
    case first(Int)
    /// These UTF-16 units selected.
    case range(Range<Int>)
    /// A press and where the pointer is now, from the top left of the field's box: the caret is at the pointer, and a
    /// drag selects.
    case points(from: CGPoint, to: CGPoint)
}

/// Brings the keyboard to a text field and puts the caret, also before the field is on screen: SwiftUI makes it after
/// the press or the Tab that asked for it.
@MainActor
final class NInputHand {
    /// The field never got the keyboard.
    var failed: (() -> Void)?
    /// An `NSTextField`, or the text view of a text area.
    private weak var field: NSView?
    /// The box that `points` count from.
    private weak var box: NSView?
    private var start: NInputStart?
    private var checks = 0
    private var isWaiting = false

    /// SwiftUI moves its own focus while it changes its views, which can take the keyboard back once or twice.
    private static let checks = 3

    /// The text view with the caret while the field has the keyboard: a text field types through its window's.
    var editor: NSTextView? {
        if let text = field as? NSTextView {
            return text.window?.firstResponder === text ? text : nil
        }
        return (field as? NSTextField)?.currentEditor() as? NSTextView
    }

    /// The field came into a window.
    func attach(_ field: NSView, in box: NSView) {
        self.field = field
        self.box = box
        if start != nil {
            later { $0.put() }
        }
    }

    /// Whether the field's owner should hear that the keyboard came or went. While it settles, a loss may not last:
    /// `failed` tells about one that does.
    func passes(focus: Bool) -> Bool { focus || start == nil }

    func take(_ start: NInputStart) {
        self.start = start
        checks = Self.checks
        put()
    }

    /// Gives the keyboard to nobody.
    func leave() {
        start = nil
        if let editor {
            editor.window?.makeFirstResponder(nil)
        }
    }

    private func put() {
        guard let start, let field, let window = field.window else {
            return
        }
        box?.layoutSubtreeIfNeeded()
        let isNew = editor == nil
        if isNew {
            window.makeFirstResponder(field)
        }
        if let editor {
            if isNew {
                // The text at rest shows its start, which is what the pointer was on.
                editor.scrollRangeToVisible(NSRange(location: 0, length: 0))
            }
            select(start, in: editor)
        }
        later { $0.check() }
    }

    /// Takes the keyboard again when nobody has it now, a few times at most.
    private func check() {
        guard start != nil, let field, let window = field.window else {
            return
        }
        checks -= 1
        if editor != nil {
            if checks > 0 {
                later { $0.check() }
            } else {
                start = nil
            }
        } else if checks > 0, isFree(window, for: field) {
            put()
        } else {
            start = nil
            failed?()
        }
    }

    /// Whether the keyboard is with nothing, or with SwiftUI's own view around the field.
    private func isFree(_ window: NSWindow, for field: NSView) -> Bool {
        guard let holder = window.firstResponder as? NSView else {
            return true
        }
        return field.isDescendant(of: holder)
    }

    private func later(_ work: @escaping @MainActor (NInputHand) -> Void) {
        guard !isWaiting else {
            return
        }
        isWaiting = true
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                if let self {
                    self.isWaiting = false
                    work(self)
                }
            }
        }
    }

    private func select(_ start: NInputStart, in editor: NSTextView) {
        let length = (editor.string as NSString).length
        switch start {
        case .all:
            editor.setSelectedRange(NSRange(location: 0, length: length))
        case .end:
            editor.setSelectedRange(NSRange(location: length, length: 0))
            editor.scrollRangeToVisible(NSRange(location: length, length: 0))
        case .first(let count):
            editor.setSelectedRange(NSRange(location: 0, length: min(count, length)))
        case .range(let range):
            let part = range.clamped(to: 0..<length)
            editor.setSelectedRange(NSRange(location: part.lowerBound, length: part.count))
        case .points(let from, let to):
            let (one, other) = (index(at: from, in: editor), index(at: to, in: editor))
            editor.setSelectedRange(NSRange(location: min(one, other), length: abs(other - one)))
        }
    }

    /// The place between two characters nearest to a point of the box.
    private func index(at point: CGPoint, in editor: NSTextView) -> Int {
        guard let box else {
            return 0
        }
        // A field's only line takes a press anywhere in its height.
        let spot = editor.isFieldEditor ? CGPoint(x: point.x, y: box.bounds.midY) : point
        let index = editor.characterIndexForInsertion(at: editor.convert(spot, from: box))
        return min(index, (editor.string as NSString).length)
    }
}
