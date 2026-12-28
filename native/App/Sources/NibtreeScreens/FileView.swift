import AppKit
import NibtreeKit
import NibtreeTokens
import NibtreeUI
import SwiftUI

/// The tab of a file (`src/lib/views/files/FileView.svelte`): its bar, what happened to it on disk, and its text.
struct FileView: View {
    let file: FileStore
    /// The group it is in, whose view of the text it shows.
    let group: EditorGroup
    let files: FilesInEditor
    let store: WorkspaceStore
    let settings: SettingsStore
    let bar: NavigationBar
    let earlyKeys: EarlyKeys<NSEvent>
    let close: () -> Void

    var body: some View {
        NStack(gap: .none, grow: true, surface: .editor) {
            if parts.isShown, placement != .bottom {
                toolbar
            }
            if let outside = file.outside {
                FileOutsideNotice(file: file, outside: outside)
            }
            content
            if parts.isShown, placement == .bottom {
                toolbar
            }
        }
    }

    private var placement: FileToolbarPlacement { settings.preferences[Preferences.fileToolbar] }

    /// The arrows between changes, Blame and the Markdown switch come with parts 32, 34 and 54.
    private var parts: FileToolbar {
        FileToolbar(settings.preferences, hasGitTools: false, isMarkdown: false)
    }

    private var toolbar: some View {
        FileBar(
            crumbs: NavigationCrumbs(
                bar: bar, place: .group(group.id), target: bar.target(of: group), earlyKeys: earlyKeys),
            parts: parts, isAtBottom: placement == .bottom, isDirty: file.isDirty, tone: store.tone(of: file.path),
            copyPath: { files.copyPath(of: file.path) })
    }

    @ViewBuilder
    private var content: some View {
        if let problem = file.problem {
            NEmptyState(title: problem) {
                if file.canRetry {
                    RetryButton { await file.retry() }
                } else {
                    NButton("Close", action: close)
                }
            }
        } else if let words = file.shownInstead {
            NEmptyState(title: words, titleTone: .dim)
        } else if file.details != nil {
            TabEditor(
                editor: file.editor, groupId: group.id, language: NCodeLanguage(of: file.path), label: file.name,
                settings: settings)
        } else {
            NEmptyState(title: "Loading...", titleTone: .dim, delayed: true)
        }
    }
}

/// The tab of a text that is in no file yet (`src/lib/views/files/UntitledView.svelte`).
struct UntitledView: View {
    let text: UntitledStore
    let groupId: Int
    let settings: SettingsStore

    var body: some View {
        NStack(gap: .none, grow: true, surface: .editor) {
            if let problem = text.problem {
                NEmptyState(title: problem) {
                    RetryButton { await text.retry() }
                }
            } else {
                TabEditor(
                    editor: text.editor, groupId: groupId, language: .plain, label: UntitledTab.title,
                    settings: settings)
            }
        }
    }
}

/// For a kept text that could not be read. Its tab closes as every unsaved one, with a question.
private struct RetryButton: View {
    let retry: @MainActor () async -> Void

    var body: some View {
        NButton("Try Again") {
            Task { await retry() }
        }
    }
}

/// A picture or a PDF, until part 56 shows it.
struct MediaPlaceholder: View {
    let path: String

    var body: some View {
        NEmptyState(
            title: FilePath.split(path).name, hint: FilesInEditor.mediaText, icon: .file,
            titleTone: .dim)
    }
}

/// The text of a tab.
private struct TabEditor: View {
    let editor: OpenEditor
    let groupId: Int
    let language: NCodeLanguage
    let label: String
    let settings: SettingsStore

    var body: some View {
        if let pane = editor.panes[groupId] as? EditorCodePane {
            if pane.code.finder.isOpen {
                EditorFindBar(pane: pane.code, settings: settings)
            }
            NCodeEditor(
                pane: pane.code, language: isColored ? language : .plain,
                wrap: settings.preferences[Preferences.wordWrap], label: label
            )
            .onChange(of: EditorLook(settings.preferences, for: .file), initial: true) { _, look in
                look.apply(to: pane.code)
            }
            .onChange(of: settings.preferences[Preferences.mouseWheelZoom], initial: true) { _, isOn in
                EditorZoom.listen(pane.code, isOn: isOn, settings)
            }
            .onChange(of: language, initial: true) { _, language in
                pane.code.commentLanguage = language
            }
        } else {
            NSpacer()
        }
    }

    private var isColored: Bool { settings.preferences[Preferences.syntaxHighlighting] }
}

/// The file on disk is not the one the edits were made on. The current app says nothing and writes over it.
private struct FileOutsideNotice: View {
    let file: FileStore
    let outside: FileStore.Outside

    var body: some View {
        switch outside {
        case .changed:
            NNotice(
                "This file changed on disk while you have unsaved changes. Saving asks before it overwrites it.",
                tone: .warning, variant: .banner
            ) {
                NButton("Revert File", size: .tiny) {
                    Task { await file.revert() }
                }
            }
        case .deleted:
            NNotice(
                "This file no longer exists on disk. Save to write it again.", tone: .warning, variant: .banner)
        }
    }
}

extension NCodeLanguage {
    /// By the file's name; plain for what has no colors here yet.
    init(of filePath: String) {
        self =
            switch FileLanguage.grammar(of: filePath) {
            case nil: .plain
            case .typescript: .ts
            case .tsx: .tsx
            case .javascript: .js
            case .svelte: .svelte
            case .html: .html
            case .css: .css
            case .json: .json
            case .markdown: .md
            case .python: .python
            case .rust: .rust
            case .php: .php
            case .yaml: .yaml
            case .sql: .sql
            case .go: .go
            case .java: .java
            case .xml: .xml
            case .cpp: .cpp
            case .kotlin: .kotlin
            case .csharp: .csharp
            case .swift: .swift
            case .ruby: .ruby
            case .shell: .shell
            case .toml: .toml
            case .dockerfile: .dockerfile
            }
    }
}
