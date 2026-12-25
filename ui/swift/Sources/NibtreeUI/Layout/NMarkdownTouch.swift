import AppKit
import SwiftUI

/// What a click in a page does.
struct NMarkdownActions {
    let press: @MainActor (NMarkdownSheet.Press) -> Void
    let follow: @MainActor (Int) -> Void
}

/// The pointer's shape over a page; the usual one again once it leaves.
@MainActor
final class NMarkdownCursor {
    private var cursor: NSCursor?

    func point(_ next: NSCursor?) {
        guard next !== cursor else {
            return
        }
        if cursor != nil {
            NSCursor.pop()
        }
        next?.push()
        cursor = next
    }
}

/// Clicks, links under the pointer and selecting text over a sheet, there once the pointer is. A drag selects, a double
/// click selects a word, Cmd+A all of it, and Cmd+C copies.
struct NMarkdownTouch: View {
    /// A click may move this far.
    private static let slack: CGFloat = 3

    let sheet: @MainActor () -> NMarkdownSheet?
    @Binding var marks: NMarkdownMarks
    let actions: NMarkdownActions
    @State private var cursor = NMarkdownCursor()
    @FocusState private var focused: Bool

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let spot): point(at: spot)
                case .ended: leave()
                }
            }
            .onDisappear(perform: leave)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in select(drag) }
                    .onEnded { drag in finish(drag) }
            )
            .focusable()
            .focusEffectDisabled()
            .focused($focused)
            .onCopyCommand(perform: copied)
            .onCommand(#selector(NSText.selectAll(_:)), perform: selectAll)
    }

    private func point(at spot: CGPoint) {
        guard let sheet = sheet() else {
            return
        }
        let link = sheet.link(at: spot)
        if link != marks.link {
            marks.link = link
        }
        let isButton = link != nil || sheet.press(at: spot) != nil
        let isText = sheet.words.contains { $0.contains(spot) }
        cursor.point(isButton ? .pointingHand : isText ? .iBeam : nil)
    }

    private func leave() {
        cursor.point(nil)
        if marks.link != nil {
            marks.link = nil
        }
    }

    private func moved(_ drag: DragGesture.Value) -> Bool {
        abs(drag.translation.width) > Self.slack || abs(drag.translation.height) > Self.slack
    }

    private func select(_ drag: DragGesture.Value) {
        focused = true
        guard moved(drag), let sheet = sheet(), let from = sheet.position(at: drag.startLocation),
            let to = sheet.position(at: drag.location)
        else {
            return
        }
        marks.selected = from == to ? nil : min(from, to)..<max(from, to)
    }

    private func finish(_ drag: DragGesture.Value) {
        guard !moved(drag), let sheet = sheet() else {
            return
        }
        if NSApp.currentEvent?.clickCount == 2 {
            marks.selected = sheet.position(at: drag.location).flatMap { sheet.word(at: $0) }
            return
        }
        marks.selected = nil
        if let link = sheet.link(at: drag.location) {
            actions.follow(link)
        } else if let press = sheet.press(at: drag.location) {
            actions.press(press)
        }
    }

    private var copied: (() -> [NSItemProvider])? {
        guard let selected = marks.selected else {
            return nil
        }
        return {
            let text = sheet()?.string(selected) ?? ""
            return [NSItemProvider(object: text as NSString)]
        }
    }

    private func selectAll() {
        if let length = sheet()?.text.length, length > 0 {
            marks.selected = 0..<length
        }
    }
}

/// A block wider than its page, under a scroll view of its own. What is selected in it stays in it.
struct NMarkdownWide: View {
    let sheet: NMarkdownSheet
    let actions: NMarkdownActions
    @State private var marks = NMarkdownMarks()
    @State private var live = false

    var body: some View {
        let (sheet, marks) = (sheet, marks)
        ScrollView(.horizontal) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                MainActor.assumeIsolated {
                    NMarkdownInk(sheet: sheet, marks: marks, origin: .zero, top: 0, scrolling: [])
                        .draw(context, size: size)
                }
            }
            .overlay {
                if live {
                    NMarkdownTouch(sheet: { sheet }, marks: $marks, actions: actions)
                }
            }
            .frame(width: sheet.size.width, height: sheet.size.height)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .onHover { inside in
            if inside {
                live = true
            }
        }
    }
}
