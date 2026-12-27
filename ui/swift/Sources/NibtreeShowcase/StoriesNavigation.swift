import NibtreeUI
import SwiftUI

/// Stories of the Navigation group: ways to move around and to show or hide parts of a view.
extension Stories {
    static let navigation: [Story] = [
        Story("EditorTab", group: "Navigation") {
            NStack(direction: .row) {
                NEditorTab(tab: NEditorTabData(id: "a", label: "main.rs", icon: .file), active: true)
                NEditorTab(tab: NEditorTabData(id: "b", label: "README.md", preview: true))
                NEditorTab(tab: NEditorTabData(id: "c", label: "lib.rs", dirty: true))
            }
        },
        Story("TabStrip", group: "Navigation") { TabStripStory() },
        Story("SessionTabs", group: "Navigation") { SessionTabsStory() },
        Story("ActivityBar", group: "Navigation") {
            NActivityBar(
                entries: [
                    .item(NActivityItem(id: "files", icon: .file, label: "Files")),
                    .item(NActivityItem(id: "changes", icon: .gitCompare, label: "Changes", badge: 4)), .divider,
                    .spacer, .item(NActivityItem(id: "settings", icon: .settings, label: "Settings", dot: true)),
                ], active: .constant("changes"), label: "Panels", movable: true
            )
            .frame(height: 260)
        },
        Story("FileRow", group: "Navigation") {
            NStack(gap: .none) {
                NFileRow(kind: .modified, name: "main.rs", directory: "src-tauri/src")
                NFileRow(kind: .deleted, name: "old.ts", directory: "src/lib", badge: "LFS")
                NFileRow(kind: .added, name: "index.ts", directory: "src", selected: true, variant: .list)
            }
            .frame(width: 280)
        },
        Story("SidebarRow", group: "Navigation") {
            NStack(gap: .none) {
                NSidebarRow(label: "Branches", section: true, count: 12) {
                    NIconButton(icon: .plus, label: "New branch", size: .small) {}
                }
                NSidebarRow(label: "origin", icon: .cloud, expanded: true)
                NSidebarRow(label: "main", depth: .one, icon: .branch, current: true, strong: true, ahead: 2, behind: 1)
                NSidebarRow(label: "feature/old-login", depth: .one, icon: .branch, behind: 3, gone: true)
                NSidebarRow(label: "WIP on main", icon: .stash, detail: "stash@{0}", selected: true) {
                    NIconButton(icon: .trash, label: "Drop", size: .small) {}
                }
            }
            .frame(width: 280)
        },
        Story("Collapsible", group: "Navigation") { CollapsibleStory() },
        Story("Breadcrumbs", group: "Navigation") { BreadcrumbsStory() },
        Story("FontSample", group: "Editor") { FontSampleStory() },
        Story("CodeBlock", group: "Editor") {
            NStack(gap: .md) {
                NCodeBlock(text: "On branch main\nnothing to commit, working tree clean", label: "Output")
                NCodeBlock(text: "git pull --rebase origin main", variant: .command, label: "Command")
                NCodeBlock(text: "error: could not apply 4f1c2ab", variant: .detail, label: "Error")
                NCodeBlock(
                    text: (1...30).map { "\tline \($0)" }.joined(separator: "\n"), variant: .preview,
                    maxHeight: .small, label: "Gist content")
                NCodeBlock(text: "The host key is not known yet.\nTrust it?", variant: .prompt)
                NStack(direction: .row, gap: .xs, align: .center) {
                    NCodeBlock(text: "~/.nibtree", variant: .value)
                    NButton("Copy") {}
                }
            }
            .frame(width: 360)
        },
        Story("CodeView", group: "Editor") {
            NStack(gap: .md) {
                NCodeView(
                    source: [
                        "import { repoStore } from \"$lib/stores/repo.svelte\";", "",
                        "export function changedFiles(): number {",
                        "  return repoStore.status?.files.length ?? 0;", "}",
                    ].joined(separator: "\n"), language: .ts)
                NCodeView(source: "$ git push\nEverything up-to-date", lineNumbers: false, copy: false)
                NCodeView(
                    source: "# Notes\n\nSome *quiet* and **loud** words with a [link](https://nibtree.dev).",
                    language: .md)
                NCodeView(
                    source: (1...400).map { "line \($0)" }.joined(separator: "\n"), maxHeight: .small)
            }
            .frame(width: 480)
        },
        Story("PatchView", group: "Editor") { PatchViewStory() },
        Story("FindBar", group: "Editor") { FindBarStory() },
        Story("FloatingFindBar", group: "Editor") { FloatingFindBarStory() },
        Story("PeekPanel", group: "Editor") { PeekPanelStory() },
        Story("FormatToolbar", group: "Editor") { FormatToolbarStory() },
        Story("CommitGraph", group: "Editor") { CommitGraphStory() },
        Story("ImageCanvas", group: "Editor") { ImageCanvasStory() },
        Story("MediaView", group: "Editor") { MediaViewStory() },
        Story("MediaCompare", group: "Editor") { MediaCompareStory() },
        Story("MarkdownView", group: "Editor") { MarkdownViewStory() },
        Story("RichEditorHost", group: "Editor") { RichEditorHostStory() },
        Story("MarkdownPreview", group: "Editor") { MarkdownPreviewStory() },
        Story("MarkdownEditor", group: "Editor") { MarkdownEditorStory() },
        Story("CodeEditor", group: "Editor") { CodeEditorStory() },
        Story("CompletionList", group: "Editor") { CompletionListStory() },
        Story("MergeConnector", group: "Editor") { MergeConnectorStory() },
        Story("DiffFrame", group: "Editor") { DiffFrameStory() },
        Story("DiffView", group: "Editor") { DiffViewStory() },
        Story("MergeFrame", group: "Editor") { MergeFrameStory() },
        Story("MergeView", group: "Editor") { MergeViewStory() },
        Story("TerminalScreen", group: "Editor") { TerminalScreenStory() },
        Story("TerminalView", group: "Editor") { TerminalViewStory() },
    ]
}

private struct FontSampleStory: View {
    @State private var ligatures = true

    var body: some View {
        NStack(gap: .md) {
            NStack(direction: .row, gap: .xs, align: .center) {
                NSwitch(checked: $ligatures, label: "Ligatures")
                NText("Ligatures")
            }
            NFontSample(
                lines: [
                    NSampleLine("function greet(name) {"),
                    NSampleLine("  return `Hello, ${name}!`; // 0O 1lI => != ==="),
                    NSampleLine("}"),
                ], label: "Editor font", fontFamily: "JetBrains Mono, monospace", fontSize: 13, ligatures: ligatures)
            NFontSample(
                lines: [
                    NSampleLine(parts: [
                        NSamplePart("~/storefront main", dim: true), NSamplePart(" \u{276F} git log --oneline"),
                    ]),
                    NSampleLine(parts: [
                        NSamplePart("a1b2c3d", bold: true), NSamplePart(" fix: a => b != c === d -> e"),
                    ]),
                    NSampleLine("0O 1lI { } [ ] | && ||"),
                ], label: "Terminal font", variant: .terminal, fontFamily: "Menlo, monospace", fontSize: 12,
                boldWeight: 700, lineHeight: 1.2, ligatures: ligatures)
        }
        .frame(width: 420)
    }
}

private struct PatchViewStory: View {
    private let patch = [
        "diff --git a/src/cart.ts b/src/cart.ts", "--- a/src/cart.ts", "+++ b/src/cart.ts",
        "@@ -10,5 +10,6 @@ export function total(items: Item[]) {", "   const subtotal = sum(items);",
        "-  const tax = subtotal * 0.2;", "+  const tax = Math.round(subtotal * 0.2 * 100) / 100;",
        "+  log(tax);", "   return subtotal + tax;", " }",
    ].joined(separator: "\n")

    var body: some View {
        NStack(gap: .md) {
            NPatchView(
                patch: patch, note: "... the diff is cut short; open the commit to see all of it",
                label: "Change to total()")
            NStack {
                NPatchView(
                    lines: [NPatchLine(.hunk, "@@ -0,0 +1,400 @@")]
                        + (1...400).map { NPatchLine(.added, "+line \($0)") }, label: "A long patch")
            }
            .frame(height: 160)
        }
        .frame(width: 520)
    }
}

private struct CollapsibleStory: View {
    @State private var staged = true
    @State private var changes = false

    var body: some View {
        NStack {
            NCollapsible(title: "Staged", open: $staged, count: 2) { hovering in
                if hovering {
                    NIconButton(icon: .minus, label: "Unstage all", iconSize: .compact, size: .row) {}
                }
            } content: {
                NStack(paddingX: .lg) {
                    NText("src/app.ts", size: .small)
                    NText("README.md", size: .small)
                }
            }
            NCollapsible(title: "Changes", open: $changes, count: 14) {
                NText("notes.txt", size: .small)
            }
        }
        .frame(width: 280)
    }
}

private struct BreadcrumbsStory: View {
    private static let entries = [
        NCrumbEntry(id: "components", name: "components", icon: .folder, folder: true),
        NCrumbEntry(id: "app.ts", name: "app.ts", fileIcon: nil, tone: .modified),
    ]

    @State private var open: Int?

    private let crumbs = [
        NCrumb("git-merger", icon: .folderGit, kind: .repo), NCrumb("src"), NCrumb("lib"),
        NCrumb("app.ts", fileIcon: nil, kind: .file),
    ]

    var body: some View {
        NStack(gap: .md) {
            NBreadcrumbs(crumbs: crumbs, open: open) { open = open == $0 ? nil : $0 }
                .list { crumb in
                    NCrumbPopup(
                        entries: Self.entries, label: "Entries", anchor: crumb, onpick: { _ in open = nil },
                        onclose: { open = nil })
                }
            NBreadcrumbs(crumbs: crumbs, variant: .floating)
            NBreadcrumbs(crumbs: crumbs).frame(width: 160)
        }
        .frame(width: 360)
        .padding(.vertical, 24)
        .frame(height: 260, alignment: .top)
        .nibtreePopovers()
    }
}
