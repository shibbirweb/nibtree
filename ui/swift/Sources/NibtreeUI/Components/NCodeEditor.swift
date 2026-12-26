import AppKit
import SwiftUI

/// The languages an editor colors: the web's `CodeLanguage`. Svelte is read as HTML, as on the web.
public enum NCodeLanguage: String, CaseIterable, Sendable {
    case plain, ts, js, svelte, html, css, json, md, python, rust
}

/// What an app adds to a code editor, such as blame, find or change markers: the Swift side of a CodeMirror extension.
/// `onready` gets the editor's text view once it is on screen. The function it may return runs when the editor goes.
public struct NCodeEditorExtension {
    let onready: @MainActor (NSTextView) -> (@MainActor () -> Void)?

    public init(onready: @escaping @MainActor (NSTextView) -> (@MainActor () -> Void)?) {
        self.onready = onready
    }
}

/// Editable, highlighted code: the Swift side of ui/web `CodeEditor` (docs/components/CodeEditor.md). Use it for any
/// editable text; `NCodeView` only shows code. One canvas draws it at rest. It becomes a macOS text view, with its
/// undo, input methods and drag and drop, once the pointer is over it, it gets the keyboard, its code does not fit or
/// the app has `extensions`. Tab and Shift+Tab indent, Return keeps the indentation, Option+Up and Option+Down move
/// lines (with Shift they copy them), Cmd+/ comments, Shift+Cmd+K deletes a line and Cmd+Return opens one below.
///
/// `value` always comes back with "\n" at the end of its lines, as on the web. Without a `value` the editor keeps its
/// text itself. `onchange` hears edits made here, not a `value` set from outside. `extensions` are read once. An
/// app that keeps files open gives it an `NCodeDocument`, which holds the text, its caret and its undo.
public struct NCodeEditor: View {
    @Binding private var value: String
    private let language: NCodeLanguage
    private let readOnly: Bool
    private let lineNumbers: Bool
    private let wrap: Bool
    private let height: NViewHeight
    private let label: String
    private let extensions: [NCodeEditorExtension]
    private let onchange: ((String) -> Void)?
    private let document: NCodeDocument?
    @State private var live = false
    /// It became live by the keyboard or a click, so the text view takes the keyboard.
    @State private var takesKeyboard = false
    @FocusState private var focused: Bool

    public init(
        value: Binding<String> = .constant(""), language: NCodeLanguage = .plain, readOnly: Bool = false,
        lineNumbers: Bool = true, wrap: Bool = false, height: NViewHeight = .fill, label: String,
        extensions: [NCodeEditorExtension] = [], onchange: ((String) -> Void)? = nil
    ) {
        _value = value
        self.language = language
        self.readOnly = readOnly
        self.lineNumbers = lineNumbers
        self.wrap = wrap
        self.height = height
        self.label = label
        self.extensions = extensions
        self.onchange = onchange
        document = nil
    }

    /// Shows a document, which fills the room it is given. It is a text view from the start.
    public init(
        document: NCodeDocument, language: NCodeLanguage = .plain, readOnly: Bool = false, lineNumbers: Bool = true,
        wrap: Bool = false, label: String
    ) {
        _value = .constant("")
        self.document = document
        self.language = language
        self.readOnly = readOnly
        self.lineNumbers = lineNumbers
        self.wrap = wrap
        self.label = label
        height = .fill
        extensions = []
        onchange = nil
    }

    public var body: some View {
        Group {
            if let document {
                NCodeDocumentMount(document: document, props: props)
            } else if live {
                NCodeEditorMount(props: props, height: height.points, takesKeyboard: takesKeyboard)
            } else {
                resting
            }
        }
        .layoutValue(key: NStackGrows.self, value: height.points == nil)
        .layoutValue(key: NStackShrinks.self, value: height.points == nil)
        .layoutValue(key: NStackAlignSelf.self, value: .stretch)
    }

    private var resting: some View {
        let look = NCodeEditorLook(value: value, language: language, lineNumbers: lineNumbers, wrap: wrap)
        return NCodeEditorFrame(look: look, height: height.points, overflow: NOptionListOverflow(scrolls: $live)) {
            NCodeEditorFace(look: look)
        }
        .contentShape(Rectangle())
        .onHover { inside in
            if inside {
                live = true
            }
        }
        .onTapGesture { takeKeyboard() }
        .focusable(true, interactions: .edit)
        .focusEffectDisabled()
        .focused($focused)
        .onChange(of: focused) { _, now in
            if now {
                takeKeyboard()
            }
        }
        .onAppear {
            if !extensions.isEmpty {
                live = true
            }
        }
        .accessibilityRepresentation {
            TextEditor(text: $value).disabled(readOnly).accessibilityLabel(label)
        }
    }

    private func takeKeyboard() {
        takesKeyboard = true
        live = true
    }

    private var props: NCodeEditorProps {
        guard document == nil else {
            return NCodeEditorProps(
                value: "", language: language, readOnly: readOnly, lineNumbers: lineNumbers, wrap: wrap,
                label: label, extensions: [], onedit: nil)
        }
        let (binding, heard) = ($value, onchange)
        return NCodeEditorProps(
            value: value, language: language, readOnly: readOnly, lineNumbers: lineNumbers, wrap: wrap,
            label: label, extensions: extensions
        ) { text in
            binding.wrappedValue = text
            heard?(text)
        }
    }
}
