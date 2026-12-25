import NibtreeTokens
import SwiftUI

/// A short bulleted list of facts, such as the settings changed from their defaults: the Swift side of ui/web
/// `BulletList` (docs/components/BulletList.md). Plain texts wrap beside their bullet, all drawn by one canvas. The
/// `item` builder draws anything else: its views follow each other on a line like the web's inline content, on the
/// bullet's baseline, and one that does not fit starts a new line. An empty list shows `emptyText` dim.
public struct NBulletList<Item, Content: View>: View {
    private let items: [Item]
    private let label: String?
    private let emptyText: String
    private let content: (Item) -> Content
    /// The items as plain texts, when there is no builder.
    private let texts: [String]?

    public init(
        items: [Item], label: String? = nil, emptyText: String = "", @ViewBuilder item: @escaping (Item) -> Content
    ) {
        self.items = items
        self.label = label
        self.emptyText = emptyText
        content = item
        texts = nil
    }

    fileprivate init(texts: [Item], label: String?, emptyText: String) where Item == String, Content == EmptyView {
        items = texts
        self.label = label
        self.emptyText = emptyText
        content = { _ in EmptyView() }
        self.texts = texts
    }

    public var body: some View {
        if items.isEmpty {
            plain(emptyText.isEmpty ? [] : [emptyText], tone: .textDim)
        } else if let texts {
            plain(texts, tone: .text)
        } else {
            NBulletBuilt(items: items, content: content)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(label ?? "")
        }
    }

    /// A canvas has no accessibility of its own, so its texts are read as the list's value.
    private func plain(_ shown: [String], tone: GMColorToken) -> some View {
        NBulletPlain(look: NBulletListLook(texts: shown, tone: tone))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label ?? "")
            .accessibilityValue(shown.joined(separator: ", "))
    }
}

extension NBulletList where Item == String, Content == EmptyView {
    /// Each item as plain text.
    public init(items: [String], label: String? = nil, emptyText: String = "") {
        self.init(texts: items, label: label, emptyText: emptyText)
    }
}
