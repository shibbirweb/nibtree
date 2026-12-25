import AppKit
import SwiftUI

/// The props of an editor's last body.
struct NRichEditorProps {
    let docVersion: Int
    let getSource: () -> String
    let initialScroll: CGFloat
    let linkContext: () -> NLinkContext
    let loadImage: @MainActor (String) async throws -> String
    let isDark: () -> Bool
    let onedit: (NSourceEdit) -> Void
    let onlink: (NLinkTarget) -> Void
    let onleave: ((CGFloat) -> Void)?
    let onkeydown: ((NSEvent) -> Bool)?
}

/// A Markdown file being edited: MarkdownEditor.svelte's script with markdown/richEditor.ts. The source text stays the
/// truth. An edit goes into it as one small change after a pause in typing, and text changed elsewhere loads again.
@MainActor
final class NRichEditorModel {
    /// The pause in typing before an edit is written.
    private static let pause = Duration.milliseconds(300)
    /// Typing with shorter pauses is undone together.
    private static let together = Duration.milliseconds(500)
    private static let deepest = 100

    /// What a change is, for undoing neighbors at once.
    enum Change {
        case typing, deleting, other
    }

    let control = NRichEditorHostControl()
    let place = NMarkdownPlace()
    private(set) var draft = NRichDraft(NRichDocument())
    var page = NMarkdownPage(nodes: [])
    var marks = NMarkdownMarks()
    /// Why the file is only shown; empty when it can be edited.
    private(set) var notice = ""
    /// Draws the view again.
    var refresh: (() -> Void)?
    weak var surface: NRichSurface?
    /// The editor should have the keyboard once there is a view for it.
    var wantsKeyboard = true
    /// Words an input method is still composing, which are not written yet.
    var marked: NRichSelection?

    var props: NRichEditorProps?
    private var source: String?
    private var saved = NRichSource(frontMatter: "", body: "")
    private var undone: [NRichDraft] = []
    private var done: [NRichDraft] = []
    private var last: (change: Change, time: ContinuousClock.Instant)?
    private var waiting: Task<Void, Never>?
    let boxes = NRichBoxes()
    let loader = NMarkdownMediaLoader()
    var isRebuilding = false
    var measured: (sheet: NMarkdownSheet, geometry: NRichGeometry)?
    var shifts: [Int: CGFloat] = [:]
    var asked: TimeInterval?

    var isEditable: Bool { notice.isEmpty }

    init() {
        loader.onload = { [weak self] in self?.rebuildSoon() }
    }

    // MARK: The source

    /// Takes the props of a body, and reads the text the first time.
    func take(_ props: NRichEditorProps) {
        self.props = props
        if source == nil {
            load(props.getSource())
            if props.initialScroll > 0 {
                control.scroll(to: props.initialScroll)
            }
        }
    }

    /// The text may have changed elsewhere.
    func reload() {
        guard let props else {
            return
        }
        let text = props.getSource()
        if text != source {
            waiting?.cancel()
            waiting = nil
            load(text)
            mark()
        }
    }

    private func load(_ text: String) {
        let selection = draft.selection
        let isFirst = source == nil
        source = text
        let (frontMatter, body) = NRichLimits.split(text)
        let reason = NRichLimits.reason(body)
        notice = reason ?? ""
        let shown = reason == NRichLimits.tooLarge ? "" : body
        saved = NRichSource(frontMatter: frontMatter, body: shown)
        draft = NRichDraft(NRichReader.read(shown).document)
        if !isFirst {
            draft.selection = NRichSelection(
                anchor: draft.settled(selection.anchor), head: draft.settled(selection.head))
        }
        // The text has its own history.
        (undone, done, last, marked) = ([], [], nil, nil)
        shifts = [:]
        marks = NMarkdownMarks()
        rebuild()
        if !isEditable {
            control.focus()
        }
    }

    private func writeSoon() {
        waiting?.cancel()
        waiting = Task { [weak self] in
            try? await Task.sleep(for: Self.pause)
            if !Task.isCancelled {
                self?.write()
            }
        }
    }

    /// Writes an edit still waiting for its pause.
    func flush() {
        if waiting != nil {
            waiting?.cancel()
            write()
        }
    }

    private func write() {
        waiting = nil
        guard isEditable, let before = source else {
            return
        }
        if marked != nil {
            writeSoon()
            return
        }
        saved.save(draft.document)
        let after = saved.text
        source = after
        if let edit = NSourceEdit(from: before, to: after) {
            props?.onedit(edit)
        }
    }

    /// The editor closes. It may come back with what it shows.
    func leave() {
        props?.onleave?(control.top)
        flush()
    }

    // MARK: Editing

    /// Makes a change that can be undone. Whether the document is another one now.
    @discardableResult
    func edit(_ change: Change = .other, _ make: (inout NRichDraft) -> Void) -> Bool {
        guard isEditable else {
            return false
        }
        let before = draft
        make(&draft)
        let isChanged = draft.document != before.document
        if isChanged {
            let now = ContinuousClock.now
            let goesOn = change != .other && last?.change == change
                && last.map { now - $0.time < Self.together } ?? false
            if !goesOn {
                undone.append(before)
                if undone.count > Self.deepest {
                    undone.removeFirst()
                }
            }
            last = (change, now)
            done = []
            writeSoon()
        }
        changed(isDocument: isChanged)
        return isChanged
    }

    /// Moves the selection.
    func select(_ selection: NRichSelection) {
        last = nil
        draft.selection = selection
        draft.typing = nil
        changed(isDocument: false)
    }

    func undo() {
        if isEditable, let next = undone.popLast() {
            done.append(draft)
            go(to: next)
        }
    }

    func redo() {
        if isEditable, let next = done.popLast() {
            undone.append(draft)
            go(to: next)
        }
    }

    private func go(to next: NRichDraft) {
        draft = next
        last = nil
        marked = nil
        writeSoon()
        changed(isDocument: true)
    }

    private func changed(isDocument: Bool) {
        if isDocument {
            rebuild()
        }
        if let geometry, geometry.reveal(draft.caret) {
            shifts = geometry.shifts
        }
        mark()
        surface?.caretMoved()
    }
}
