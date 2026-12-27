import SwiftUI

/// What a word is, which its badge shows; keywords and words of the text have none.
public enum NCompletionType: String, CaseIterable, Sendable {
    case function, method, property, `class`, variable, namespace, interface, type, `enum`, constant, keyword, text
}

/// A word of a completion list. `ranges` are the typed letters in it, [start, end) in UTF-16 units.
public struct NCompletionItem: Hashable, Sendable {
    public let label: String
    public let type: NCompletionType?
    public let ranges: [Range<Int>]

    public init(_ label: String, type: NCompletionType? = nil, ranges: [Range<Int>] = []) {
        self.label = label
        self.type = type
        self.ranges = ranges
    }
}

/// The words an editor offers while somebody types, each with a badge for its kind and the typed letters marked: the
/// Swift side of ui/web `CompletionList` (docs/components/CompletionList.md). It never takes the keyboard: whoever
/// shows it moves `selected`, which scrolls into view. A code editor shows its own list by itself (`NCodeAids`). One
/// canvas draws a list whose rows all fit; a longer one is an AppKit view that scrolls.
public struct NCompletionList: View {
    private let look: NCompletionListLook
    private let selected: Int
    private let label: String
    private let onselect: ((Int) -> Void)?

    public init(
        items: [NCompletionItem], selected: Int = 0, label: String = "Completions",
        onselect: ((Int) -> Void)? = nil
    ) {
        look = NCompletionListLook(items)
        self.selected = selected
        self.label = label
        self.onselect = onselect
    }

    public var body: some View {
        let size = look.size
        Group {
            if look.scrolls {
                NCompletionListMount(look: look, selected: selected, label: label, onselect: onselect)
            } else {
                resting
            }
        }
        .frame(width: size.width + 2 * NPopupBox.reach, height: size.height + 2 * NPopupBox.reach)
        .padding(-NPopupBox.reach)
    }

    private var resting: some View {
        let (look, selected) = (look, selected)
        return Canvas(opaque: false, rendersAsynchronously: false) { context, _ in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    look.draw(selected: selected, top: 0, palette: palette, scale: scale, in: cg)
                }
            }
        }
        .contentShape(Rectangle().inset(by: NPopupBox.reach))
        .onTapGesture { point in
            if let row = look.row(at: point, top: 0) {
                onselect?(row)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(look.items.indices.contains(selected) ? look.items[selected].label : "")
    }
}

private struct NCompletionListMount: NSViewRepresentable {
    let look: NCompletionListLook
    let selected: Int
    let label: String
    let onselect: ((Int) -> Void)?

    func makeNSView(context: Context) -> NCompletionListView { NCompletionListView() }

    func updateNSView(_ view: NCompletionListView, context: Context) {
        view.onselect = onselect
        view.setAccessibilityLabel(label)
        view.show(look, selected: selected, palette: context.environment.nibtreePalette)
    }
}
