import NibtreeTokens
import SwiftUI

/// Read-only, highlighted code with line numbers and a Copy button: the Swift side of ui/web `CodeView`
/// (docs/components/CodeView.md). Use it to show code or output, never for editing. One canvas draws it at rest. It
/// becomes selectable text once the pointer is over it, and a scroll view, under macOS's own scroll bars, once the
/// code does not fit; lines never wrap. Code past 200 lines is drawn and selected 200 lines at a time. Tabs are drawn
/// as spaces, and copied as tabs by the Copy button.
public struct NCodeView: View {
    public enum Language: String, CaseIterable, Sendable {
        case svelte, html, ts, js, md, plain
    }

    private let look: NCodeViewLook
    private let source: String
    private let copies: Bool
    @State private var scrolls = false
    @State private var live = false

    public init(
        source: String, language: Language = .plain, lineNumbers: Bool = true, copy: Bool = true,
        maxHeight: NCodeHeight = .large
    ) {
        look = NCodeViewLook(source: source, language: language, lineNumbers: lineNumbers, maxHeight: maxHeight)
        self.source = source
        copies = copy
    }

    public var body: some View {
        let look = look
        let paged = scrolls || live || look.page.rows.count > NCodeViewLook.chunk
        NCodeViewFrame(look: look, overflow: scrolls ? nil : NOptionListOverflow(scrolls: $scrolls)) {
            NCodeViewFace(look: look, words: !paged)
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isStaticText)
                .accessibilityValue(source)
            if paged {
                NCodeViewPages(look: look, live: live, scrolls: scrolls)
                    .layoutValue(key: NCodeViewPart.self, value: .pages)
                    .accessibilityHidden(true)
            }
            if copies {
                NCodeViewCopy(source: source)
                    .layoutValue(key: NCodeViewPart.self, value: .copy)
            }
        }
        .onHover { inside in
            if inside {
                live = true
            }
        }
    }
}
