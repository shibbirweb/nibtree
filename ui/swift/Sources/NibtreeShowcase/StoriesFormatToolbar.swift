import NibtreeUI
import SwiftUI

/// The Markdown toolbar's tools, and the same ones in a pane too narrow for one line. Heading tells where its menu
/// opens; Table is off.
struct FormatToolbarStory: View {
    @State private var event = "Press a tool"

    private let items: [NFormatTool?] = [
        NFormatTool(id: "heading", icon: .heading, label: "Heading", menu: true),
        nil,
        NFormatTool(id: "bold", icon: .bold, label: "Bold"),
        NFormatTool(id: "italic", icon: .italic, label: "Italic"),
        NFormatTool(id: "strike", icon: .strikethrough, label: "Strikethrough"),
        NFormatTool(id: "code", icon: .code, label: "Inline code"),
        NFormatTool(id: "link", icon: .link, label: "Link"),
        nil,
        NFormatTool(id: "list", icon: .list, label: "Bulleted list"),
        NFormatTool(id: "ordered", icon: .listOrdered, label: "Numbered list"),
        NFormatTool(id: "tasks", icon: .listChecks, label: "Task list"),
        nil,
        NFormatTool(id: "quote", icon: .quote, label: "Quote"),
        NFormatTool(id: "block", icon: .codeBlock, label: "Code block"),
        NFormatTool(id: "table", icon: .table, label: "Table", disabled: true),
    ]

    var body: some View {
        NStack(gap: .md) {
            NFormatToolbar(items: items, label: "Format", onAction: { press($0, $1) })
            NText(event, tone: .dim)
            NFormatToolbar(items: items, label: "Format, narrow", onAction: { press($0, $1) })
                .frame(width: 180)
        }
        .frame(width: 520)
    }

    private func press(_ toolId: String, _ frame: CGRect) {
        event = "Pressed \(toolId), its menu opens at \(Int(frame.minX)), \(Int(frame.maxY))"
    }
}
