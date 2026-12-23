import NibtreeUI
import SwiftUI

/// The web story's dialogs over a small window. The first field takes the keyboard; Escape or a click on the dim area
/// closes each one, and Cmd+Return submits the form. Drag the title of the message to move it.
struct DialogStory: View {
    private enum Shown {
        case message, form, split, panel, prompt, view
    }

    @State private var shown: Shown?
    @State private var name = ""
    @State private var password = ""
    @State private var filter = ""
    @State private var section: String? = "editor"

    private func isOpen(_ dialog: Shown) -> Binding<Bool> {
        Binding(get: { shown == dialog }, set: { shown = $0 ? dialog : nil })
    }

    private func close() {
        shown = nil
    }

    var body: some View {
        NStack(padding: .lg, align: .start) {
            NButton("Message") { shown = .message }
            NButton("New Branch... (form)") { shown = .form }
            NButton("Settings (split)") { shown = .split }
            NButton("Shortcuts (panel)") { shown = .panel }
            NButton("Password (icon)") { shown = .prompt }
            NButton("Local History (view)") { shown = .view }
        }
        .frame(width: 860, height: 620, alignment: .topLeading)
        .overlay { questions }
        .overlay { boxes }
    }

    @ViewBuilder
    private var questions: some View {
        NDialog(open: isOpen(.message), title: "Stash your changes?", movable: true) {
            NText("Checkout needs a clean working tree.", tone: .dim)
        } actions: {
            NButton("Cancel") { close() }
            NButton("Stash", variant: .primary) { close() }
        }
        NDialog(open: isOpen(.form), title: "New Branch", variant: .form, onsubmit: { close() }) {
            NField(label: "Name", hint: "Created from main", look: .compact) {
                NInput(value: $name, width: .fill, placeholder: "feature/login")
            }
            NCodeBlock(text: "git switch -c \(name.isEmpty ? "<name>" : name)", variant: .command)
        } actions: {
            NButton("Cancel") { close() }
            NButton("Create", variant: .primary, disabled: name.isEmpty) { close() }
        }
        NDialog(
            open: isOpen(.prompt), title: "Password for github.com",
            subtitle: "git asks for this to continue in storefront.", icon: .lock, enterSubmits: true,
            onsubmit: { close() }
        ) {
            NInput(value: $password, width: .fill, placeholder: "Enter submits")
        } actions: {
            NButton("Cancel") { close() }
            NButton("Continue", variant: .primary) { close() }
        }
    }

    @ViewBuilder
    private var boxes: some View {
        NDialog(
            open: isOpen(.split), title: "Settings", variant: .split, movable: true,
            contentTitle: section?.capitalized ?? ""
        ) {
            NStack(padding: .xl) { NText("The section goes here.", tone: .dim) }
        } sidebar: {
            NSideNav(
                items: [
                    NSideNavItem(id: "appearance", label: "Appearance"), NSideNavItem(id: "editor", label: "Editor"),
                    NSideNavItem(id: "git", label: "Git"),
                ], active: $section, label: "Sections")
        }
        NDialog(open: isOpen(.panel), title: "Keyboard Shortcuts", variant: .panel, width: .xlarge) {
            ForEach(1..<40) { index in
                NStack(direction: .row, paddingY: .xs, align: .center, justify: .between) {
                    NText("Command \(index)")
                    NKbd(keys: "⌘\(index)")
                }
            }
        } toolbar: {
            NToolbar(variant: .dialog, label: "Filter") {
                NSearchField(value: $filter, placeholder: "Filter shortcuts", label: "Filter shortcuts")
            }
        } footnote: {
            NLink("Edit keys in Settings", size: .small) {}
        } actions: {
            NButton("Close") { close() }
        }
        NDialog(
            open: isOpen(.view), title: "Local History: cart.ts", variant: .view, subtitle: "storefront/src/lib",
            icon: .history
        ) {
            NStack(direction: .row, grow: true) {
                NStack(padding: .md, surface: .alt) { NText("Today") }
                NStack(padding: .md, grow: true) { NText("The diff goes here, filling the box.", tone: .dim) }
            }
        }
    }
}
