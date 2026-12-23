import NibtreeUI
import SwiftUI

/// The web story's commits, a rebase like the app's (actions, groups and a message, dragged by the row), and a list
/// that scrolls while a drag is near its edges.
struct ReorderListStory: View {
    private struct Commit {
        let id, subject: String
        var action = "pick"
        var branch = "main"
    }

    private static let actions = ["pick", "reword", "drop"].map { action in
        NSelectOption(value: action, label: action.capitalized)
    }

    @State private var commits = [
        Commit(id: "a1b2c3d", subject: "Add tax rules"),
        Commit(id: "b2c3d4e", subject: "Round tax to cents"),
        Commit(id: "c3d4e5f", subject: "Fix a typo"),
    ]
    @State private var steps = [
        Commit(id: "a1b2c3d", subject: "Add tax rules"),
        Commit(id: "b2c3d4e", subject: "Round tax to cents", action: "reword"),
        Commit(id: "c3d4e5f", subject: "Add the cart page", branch: "feature/cart"),
        Commit(id: "d4e5f6a", subject: "Show the cart's total", branch: "feature/cart"),
    ]
    @State private var message = "Round tax to cents"
    @State private var files = (1...30).map { "step-\($0).sh" }

    private func setAction(_ index: Int, _ action: String) {
        steps[index].action = action
    }

    /// P, R and D on a focused row pick its action, as in the app's rebase.
    private func press(_ press: KeyPress, _ index: Int) -> KeyPress.Result {
        guard let action = Self.actions.first(where: { $0.value.hasPrefix(press.characters.lowercased()) }) else {
            return .ignored
        }
        setAction(index, action.value)
        return .handled
    }

    var body: some View {
        NStack(gap: .md) {
            NText("by the grip, or Option+Up and Option+Down on a row", variant: .sectionLabel)
            NReorderList(
                items: commits, itemKey: { $0.id }, label: "Commits to rebase",
                onReorder: { commits = NReorder.movedItems(commits, from: $0, to: $1) }
            ) { commit, _ in
                NText(commit.id, tone: .dim, size: .compact, mono: true)
                NText(commit.subject)
            }
            NText("by the row, inside its branch only; P, R and D pick an action", variant: .sectionLabel)
            rebase
            NText("30 steps: a drag near the edges scrolls, Escape cancels it", variant: .sectionLabel)
            NReorderList(
                items: files, itemKey: { $0 }, label: "Steps",
                onReorder: { files = NReorder.movedItems(files, from: $0, to: $1) }, maxHeight: .small
            ) { file, index in
                NText(file)
                NSpacer()
                NText("#\(index + 1)", tone: .dim, tabular: true)
            }
            NText("no items", variant: .sectionLabel)
            NReorderList(items: [String](), itemKey: { $0 }, label: "Nothing", onReorder: { _, _ in }) { name, _ in
                NText(name)
            }
        }
        .frame(width: 460)
    }

    private var rebase: some View {
        NReorderList(
            items: steps, itemKey: { $0.id }, label: "Steps of the rebase",
            onReorder: { steps = NReorder.movedItems(steps, from: $0, to: $1) },
            rowLabel: { "\($0.action) \($0.id) \($0.subject)" },
            canDrop: { steps[$0].branch == steps[$1].branch }, dragBy: .row, maxHeight: .large, onKey: { press($0, $1) }
        ) { step, index in
            NSelect(
                options: Self.actions,
                value: Binding(get: { step.action }, set: { action in setAction(index, action) }),
                label: "Action for \(step.id)", width: .xsmall, size: .small)
            NText(step.id, tone: .dim, size: .compact, mono: true)
            NStack(grow: true) {
                NText(step.subject, truncate: true, strike: step.action == "drop")
            }
        } heading: { step, index in
            if index == 0 || steps[index - 1].branch != step.branch {
                NSectionTitle(title: "On \(step.branch)", variant: .band)
            }
        } detail: { step, _ in
            if step.action == "reword" {
                NStack(paddingX: .md, paddingY: .xs) {
                    NTextArea(value: $message, mono: true)
                }
            }
        }
    }
}
