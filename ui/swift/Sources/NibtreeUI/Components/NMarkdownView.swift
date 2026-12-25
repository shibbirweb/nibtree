import AppKit
import NibtreeTokens
import SwiftUI

/// Rendered Markdown in the app's preview typography: headings, lists, tasks, tables, code and quotes. The Swift side
/// of ui/web `MarkdownView` (docs/components/MarkdownView.md). The library reads Markdown as the web's markdown-it does
/// and cleans the HTML in it; an app passes its own engine as `render`, which returns HTML. A task's box never changes
/// on its own: `onToggle` gets the source line (0-based) to edit. Without `onLink` a link opens in the browser.
///
/// One canvas draws the page. Under the pointer its text can be selected, and a block wider than the page scrolls
/// sideways under macOS's own scroll bar (the web's takes room below it). Images are read from `data:` and `file:`
/// addresses only, since nothing here waits for a network; another one shows its text.
public struct NMarkdownView: View {
    /// A document's typography, or release notes' (smaller).
    public enum Variant: String, CaseIterable, Sendable {
        case document, notes
    }

    private let source: String
    private let label: String
    private let render: ((String) -> String)?
    private let variant: Variant
    private let onToggle: ((Int) -> Void)?
    private let onLink: ((String) -> Void)?
    /// A page a preview made, and its number.
    private var given: (page: NMarkdownPage, version: Int)?
    @State private var place: NMarkdownPlace
    /// What it keeps, in one state: SwiftUI pays for each one.
    private struct Kept {
        var needs: NMarkdownNeeds = NMarkdownNeeds()
        var marks: NMarkdownMarks = NMarkdownMarks()
        var turned: Set<Int> = []
        var live: Bool = false
    }

    @State private var kept = Kept()
    private var needs: NMarkdownNeeds { get { kept.needs } nonmutating set { kept.needs = newValue } }
    private var marks: NMarkdownMarks { get { kept.marks } nonmutating set { kept.marks = newValue } }
    private var turned: Set<Int> { get { kept.turned } nonmutating set { kept.turned = newValue } }
    private var live: Bool { get { kept.live } nonmutating set { kept.live = newValue } }

    public init(
        source: String, label: String, render: ((String) -> String)? = nil, variant: Variant = .document,
        onToggle: ((Int) -> Void)? = nil, onLink: ((String) -> Void)? = nil
    ) {
        self.source = source
        self.label = label
        self.render = render
        self.variant = variant
        self.onToggle = onToggle
        self.onLink = onLink
        _place = State(initialValue: NMarkdownPlace())
    }

    /// A page made by `NMarkdownPreview`, which finds in `place` where it was laid out. The selection goes with each
    /// new `version`; the folds stay while there are as many.
    init(
        page: NMarkdownPage, version: Int, label: String, place: NMarkdownPlace, onToggle: @escaping (Int) -> Void,
        onLink: @escaping (String) -> Void
    ) {
        self.init(source: "", label: label, onToggle: onToggle, onLink: onLink)
        given = (page, version)
        _place = State(initialValue: place)
    }

    public var body: some View {
        let page = page
        let actions = NMarkdownActions(press: press) { follow(page.links[$0]) }
        NMarkdownFrame(
            page: page, place: place, turned: turned, report: NMarkdownReport(needs: $kept.needs, known: needs)
        ) {
            NMarkdownCanvas(page: page, place: place, turned: turned, marks: marks, needs: needs)
            if live || !needs.wides.isEmpty {
                covers(page, actions)
            }
        }
        .onHover { inside in
            if inside {
                live = true
            }
        }
        .onChange(of: NMarkdownWatched(source: source, version: given?.version, folds: page.folds)) { before, now in
            // The selection and the folds were of the text before.
            if now.source != before.source || now.version != before.version {
                marks = NMarkdownMarks()
            }
            if now.source != before.source || now.folds != before.folds {
                turned = []
            }
        }
        .accessibilityRepresentation {
            NMarkdownSpoken(page: page, turned: turned, press: press, follow: follow)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(label)
        }
    }

    private var page: NMarkdownPage {
        if let given {
            return given.page
        }
        if let render {
            return NMarkdownPage.shared(html: render(source), variant: variant)
        }
        return NMarkdownPage.shared(source: source, variant: variant)
    }

    /// What few pages have: the clicks and the selection once the pointer came, and blocks that scroll sideways.
    @ViewBuilder
    private func covers(_ page: NMarkdownPage, _ actions: NMarkdownActions) -> some View {
        if live {
            NMarkdownTouch(sheet: { [place] in place.sheet }, marks: $kept.marks, actions: actions)
                .layoutValue(key: NMarkdownPart.self, value: .touch)
        }
        wides(page, actions)
    }

    private func wides(_ page: NMarkdownPage, _ actions: NMarkdownActions) -> some View {
        let sheet = place.width.map { page.sheet(width: $0, turned: turned) }
        return ForEach(needs.wides.sorted(), id: \.self) { id in
            if let wide = sheet?.wides[id]?.sheet {
                NMarkdownWide(sheet: wide, actions: actions)
                    .layoutValue(key: NMarkdownPart.self, value: .wide(id))
            }
        }
    }

    private func press(_ press: NMarkdownSheet.Press) {
        switch press {
        case .task(let line):
            if line >= 0 {
                onToggle?(line)
            }
        case .fold(let id):
            marks.selected = nil
            turned.formSymmetricDifference([id])
        }
    }

    private func follow(_ address: String) {
        if let onLink {
            onLink(address)
        } else if let url = URL(string: address), ["http", "https", "mailto"].contains(url.scheme?.lowercased()) {
            NSWorkspace.shared.open(url)
        }
    }
}

/// What a page's selection and folds belong to.
private struct NMarkdownWatched: Equatable {
    let source: String
    let version: Int?
    let folds: Int
}

/// The page as VoiceOver reads it: its blocks one after the other, with buttons for its tasks, folds and links.
private struct NMarkdownSpoken: View {
    let page: NMarkdownPage
    let turned: Set<Int>
    let press: @MainActor (NMarkdownSheet.Press) -> Void
    let follow: @MainActor (String) -> Void

    var body: some View {
        let parts = page.parts(turned: turned)
        VStack {
            ForEach(parts.indices, id: \.self) { index in
                part(parts[index])
            }
        }
    }

    @ViewBuilder
    private func part(_ part: NMarkdownPage.Part) -> some View {
        if let task = part.tasks.first {
            Button(part.text) { press(.task(task.line)) }
                .accessibilityAddTraits(.isToggle)
                .accessibilityValue(task.isDone ? "checked" : "not checked")
        } else if let fold = part.fold {
            Button(part.text) { press(.fold(fold)) }
        } else {
            Text(part.text).accessibilityAddTraits(part.isTitle ? .isHeader : [])
        }
        ForEach(part.links.indices, id: \.self) { index in
            Button(part.links[index].words) { follow(part.links[index].address) }
                .accessibilityAddTraits(.isLink)
        }
    }
}
