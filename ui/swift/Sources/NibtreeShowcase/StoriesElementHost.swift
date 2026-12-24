import AppKit
import NibtreeUI
import SwiftUI

/// One AppKit view the "app" made itself, moved between two hosts: what is typed in it stays.
struct ElementHostStory: View {
    @MainActor
    final class Slots {
        var panel: NSView?
        var tab: NSView?

        private let field: NSTextField = {
            let field = NSTextField(string: "Type here, then move it")
            field.autoresizingMask = [.width]
            return field
        }()

        func move(toTab: Bool) {
            guard let slot = toTab ? tab : panel else {
                return
            }
            field.frame = CGRect(x: 0, y: 0, width: slot.bounds.width, height: 24)
            slot.addSubview(field)
        }
    }

    @State private var slots = Slots()
    @State private var inTab = false
    @State private var hidden = false

    var body: some View {
        NStack(gap: .sm) {
            NStack(direction: .row, gap: .sm, align: .center) {
                NButton("Move it") {
                    inTab.toggle()
                    slots.move(toTab: inTab)
                }
                NButton(hidden ? "Show the panel slot" : "Hide the panel slot") { hidden.toggle() }
            }
            NText("The same view moves; nothing inside it starts over.", tone: .dim)
            NGrid(columns: .two) {
                NCard(label: "Panel", padded: true) {
                    NElementHost(
                        label: "Panel slot", surface: .editor, hidden: hidden, clip: true,
                        onready: { element in
                            slots.panel = element
                            slots.move(toTab: inTab)
                            return { slots.panel = nil }
                        })
                }
                NCard(label: "Editor tab", padded: true) {
                    NElementHost(
                        label: "Tab slot", surface: .editor, clip: true,
                        onready: { element in
                            slots.tab = element
                            return { slots.tab = nil }
                        })
                }
            }
        }
        .frame(width: 480)
    }
}
