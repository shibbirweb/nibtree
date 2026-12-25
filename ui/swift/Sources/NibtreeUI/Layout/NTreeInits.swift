import NibtreeTokens
import SwiftUI

extension NTree where CustomIcon == EmptyView, Detail == EmptyView {
    /// A tree with named icons and no detail.
    public init(
        nodes: [Node], label: String, expanded: Binding<[String]> = .constant([]),
        selected: Binding<String?> = .constant(nil), multiple: Bool = false,
        selection: Binding<[String]> = .constant([]), focused: Bool = true, height: NViewHeight = .fill,
        renaming: Binding<String?> = .constant(nil), reveal: NRevealPlace = .nearest, draggable: Bool = false,
        dropRoot: Bool = false, empty: String = "",
        iconFor: @escaping (Node, Bool) -> GMIconName? = { node, _ in node.children == nil ? .file : .folder },
        decorate: @escaping (Node) -> NTreeDecoration? = { _ in nil },
        canDrag: @escaping (Node) -> Bool = { _ in true }, onclick: ((Node) -> Void)? = nil,
        onkeydown: ((KeyPress) -> KeyPress.Result)? = nil,
        onbackgroundmenu: ((CGPoint) -> Void)? = nil, onopen: ((Node) -> Void)? = nil,
        onrename: ((Node, String) -> Void)? = nil, ondrop: (([String], Node?, NTreeDropMode) -> Void)? = nil,
        oncontextmenu: ((Node, CGPoint) -> Void)? = nil
    ) {
        self.init(
            nodes: nodes, label: label, expanded: expanded, selected: selected, multiple: multiple,
            selection: selection, focused: focused, height: height, renaming: renaming, reveal: reveal,
            draggable: draggable, dropRoot: dropRoot, empty: empty, iconFor: iconFor, decorate: decorate,
            canDrag: canDrag, onclick: onclick, onkeydown: onkeydown, onbackgroundmenu: onbackgroundmenu,
            onopen: onopen, onrename: onrename, ondrop: ondrop, oncontextmenu: oncontextmenu,
            detail: { _ in EmptyView() }, customIcon: { _, _ in EmptyView() })
    }
}

extension NTree where CustomIcon == EmptyView {
    /// A tree with named icons and a detail.
    public init(
        nodes: [Node], label: String, expanded: Binding<[String]> = .constant([]),
        selected: Binding<String?> = .constant(nil), multiple: Bool = false,
        selection: Binding<[String]> = .constant([]), focused: Bool = true, height: NViewHeight = .fill,
        renaming: Binding<String?> = .constant(nil), reveal: NRevealPlace = .nearest, draggable: Bool = false,
        dropRoot: Bool = false, empty: String = "",
        iconFor: @escaping (Node, Bool) -> GMIconName? = { node, _ in node.children == nil ? .file : .folder },
        decorate: @escaping (Node) -> NTreeDecoration? = { _ in nil },
        canDrag: @escaping (Node) -> Bool = { _ in true }, onclick: ((Node) -> Void)? = nil,
        onkeydown: ((KeyPress) -> KeyPress.Result)? = nil,
        onbackgroundmenu: ((CGPoint) -> Void)? = nil, onopen: ((Node) -> Void)? = nil,
        onrename: ((Node, String) -> Void)? = nil, ondrop: (([String], Node?, NTreeDropMode) -> Void)? = nil,
        oncontextmenu: ((Node, CGPoint) -> Void)? = nil,
        @ViewBuilder detail: @escaping (Node) -> Detail
    ) {
        self.init(
            nodes: nodes, label: label, expanded: expanded, selected: selected, multiple: multiple,
            selection: selection, focused: focused, height: height, renaming: renaming, reveal: reveal,
            draggable: draggable, dropRoot: dropRoot, empty: empty, iconFor: iconFor, decorate: decorate,
            canDrag: canDrag, onclick: onclick, onkeydown: onkeydown, onbackgroundmenu: onbackgroundmenu,
            onopen: onopen, onrename: onrename, ondrop: ondrop, oncontextmenu: oncontextmenu, detail: detail,
            customIcon: { _, _ in EmptyView() })
    }
}

extension NTree where Detail == EmptyView {
    /// A tree that draws its own icons, with no detail.
    public init(
        nodes: [Node], label: String, expanded: Binding<[String]> = .constant([]),
        selected: Binding<String?> = .constant(nil), multiple: Bool = false,
        selection: Binding<[String]> = .constant([]), focused: Bool = true, height: NViewHeight = .fill,
        renaming: Binding<String?> = .constant(nil), reveal: NRevealPlace = .nearest, draggable: Bool = false,
        dropRoot: Bool = false, empty: String = "",
        decorate: @escaping (Node) -> NTreeDecoration? = { _ in nil },
        canDrag: @escaping (Node) -> Bool = { _ in true }, onclick: ((Node) -> Void)? = nil,
        onkeydown: ((KeyPress) -> KeyPress.Result)? = nil,
        onbackgroundmenu: ((CGPoint) -> Void)? = nil, onopen: ((Node) -> Void)? = nil,
        onrename: ((Node, String) -> Void)? = nil, ondrop: (([String], Node?, NTreeDropMode) -> Void)? = nil,
        oncontextmenu: ((Node, CGPoint) -> Void)? = nil,
        @ViewBuilder customIcon: @escaping (Node, Bool) -> CustomIcon
    ) {
        self.init(
            nodes: nodes, label: label, expanded: expanded, selected: selected, multiple: multiple,
            selection: selection, focused: focused, height: height, renaming: renaming, reveal: reveal,
            draggable: draggable, dropRoot: dropRoot, empty: empty, decorate: decorate,
            canDrag: canDrag, onclick: onclick, onkeydown: onkeydown, onbackgroundmenu: onbackgroundmenu,
            onopen: onopen, onrename: onrename, ondrop: ondrop, oncontextmenu: oncontextmenu,
            detail: { _ in EmptyView() }, customIcon: customIcon)
    }
}
