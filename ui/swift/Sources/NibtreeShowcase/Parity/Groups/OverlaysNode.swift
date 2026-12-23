import NibtreeTokens
import NibtreeUI
import SwiftUI

/// The overlay components, resolved from a scenario node.
enum OverlaysNode: Sendable {
    case toastHost(items: [NToastItem])
    case windowLayer(label: String, children: [ResolvedNode])
    case popover(PopoverProps, trigger: [ResolvedNode], children: [ResolvedNode])
    case menu(MenuProps)
    case menuButton(MenuButtonProps)
    case choiceMenu(title: String, status: String, choices: [NChoiceMenuItem<String>], value: String)
    case menuBar(menus: [NMenuBarMenu], label: String, surface: NMenuBarSurface)
    case crumbPopup(CrumbPopupProps)
    case dialog(DialogProps, slots: DialogSlots)
    case commandPalette(CommandPaletteProps, slots: CommandPaletteSlots)

    struct MenuProps: Sendable {
        let items: [NMenuItem]
        let x: Double
        let y: Double
        let alignEnd: Bool
        let keyboard: Bool
        let label: String
    }

    struct MenuButtonProps: Sendable {
        let items: [NMenuItem]
        let label: String
        let icon: GMIconName
        let text: String
        let alignEnd: Bool
        let disabled: Bool
    }

    struct PopoverProps: Sendable {
        let open: Bool
        let label: String
        let placement: NPopoverPlacement
        let align: NPopoverAlign
        let width: NPopoverWidth
        let padding: NPopoverPadding
        let textSize: NPopoverTextSize
        let layer: NPopoverLayer
        let autofocus: Bool
    }

    init?(_ node: ScenarioNode) {
        switch node.component {
        case "ToastHost":
            self = .toastHost(items: (node.list("items") ?? []).compactMap { Self.toast($0) })
        case "WindowLayer":
            self = .windowLayer(label: node.string("label") ?? "", children: ResolvedNode.list(node.children))
        case "Popover":
            self = .popover(
                PopoverProps(
                    open: node.flag("open"), label: node.string("label") ?? "",
                    placement: node.string("placement").flatMap(NPopoverPlacement.init(rawValue:)) ?? .below,
                    align: node.string("align").flatMap(NPopoverAlign.init(rawValue:)) ?? .start,
                    width: node.string("width").flatMap(NPopoverWidth.init(rawValue:)) ?? .auto,
                    padding: node.string("padding").flatMap(NPopoverPadding.init(rawValue:)) ?? .menu,
                    textSize: node.string("textSize").flatMap(NPopoverTextSize.init(rawValue:)) ?? .normal,
                    layer: node.string("layer").flatMap(NPopoverLayer.init(rawValue:)) ?? .anchor,
                    autofocus: node.flag("autofocus")),
                trigger: ResolvedNode.list(node.slots?["trigger"]), children: ResolvedNode.list(node.children))
        case "Menu":
            self = .menu(
                MenuProps(
                    items: Self.menuItems(node.list("items") ?? []), x: node.number("x") ?? 0,
                    y: node.number("y") ?? 0, alignEnd: node.flag("alignEnd"), keyboard: node.flag("keyboard"),
                    label: node.string("label") ?? "Menu"))
        case "MenuButton":
            self = .menuButton(
                MenuButtonProps(
                    items: Self.menuItems(node.list("items") ?? []), label: node.string("label") ?? "",
                    icon: node.string("icon").flatMap(GMIconName.init) ?? .more, text: node.string("text") ?? "",
                    alignEnd: node.flag("alignEnd"), disabled: node.flag("disabled")))
        case "ChoiceMenu":
            self = .choiceMenu(
                title: node.string("title") ?? "", status: node.string("status") ?? "",
                choices: (node.list("choices") ?? []).compactMap { Self.choice($0) },
                value: node.string("value") ?? "")
        case "MenuBar":
            self = .menuBar(
                menus: (node.list("menus") ?? []).compactMap { Self.barMenu($0) },
                label: node.string("label") ?? "Menu bar",
                surface: node.string("surface").flatMap(NMenuBarSurface.init(rawValue:)) ?? .panel)
        case "CrumbPopup":
            self = .crumbPopup(
                CrumbPopupProps(
                    entries: (node.list("entries") ?? []).compactMap { Self.crumbEntry($0) },
                    query: node.string("query") ?? "", selected: Int(node.number("selected") ?? 0),
                    placeholder: node.string("placeholder") ?? "Filter", message: node.string("message") ?? "",
                    error: node.flag("error"), note: node.string("note") ?? "", label: node.string("label") ?? "",
                    anchor: node.record("anchor").map { Self.box($0) }))
        case "Dialog":
            self = .dialog(
                DialogProps(
                    open: node.flag("open"), title: node.string("title") ?? "",
                    variant: node.string("variant").flatMap(NDialogVariant.init(rawValue:)) ?? .message,
                    subtitle: node.string("subtitle") ?? "", icon: node.string("icon").flatMap(GMIconName.init),
                    iconTone: node.string("iconTone").flatMap(NDialogHeadIconTone.init(rawValue:)) ?? .accent,
                    width: node.string("width").flatMap(NDialogWidth.init(rawValue:)),
                    urgent: node.flag("urgent"), movable: node.flag("movable"),
                    contentTitle: node.string("contentTitle") ?? "", enterSubmits: node.flag("enterSubmits"),
                    dismissible: node.flag("dismissible", default: true)),
                slots: DialogSlots(node))
        case "CommandPalette":
            self = .commandPalette(
                CommandPaletteProps(
                    open: node.flag("open"),
                    items: (node.list("items") ?? []).compactMap { $0.record.map(RowsNode.paletteItem) },
                    query: node.string("query") ?? "", placeholder: node.string("placeholder") ?? "Type to search",
                    status: node.string("status") ?? "",
                    statusTone: node.string("statusTone").flatMap(NCommandPaletteStatusTone.init(rawValue:))
                        ?? .faint,
                    emptyText: node.string("emptyText") ?? "Nothing found",
                    fieldIcon: node.string("fieldIcon").flatMap(GMIconName.init) ?? .search,
                    fieldSize: node.string("fieldSize").flatMap(NCommandPaletteFieldSize.init(rawValue:)) ?? .normal,
                    size: node.string("size").flatMap(NCommandPaletteSize.init(rawValue:)) ?? .normal,
                    label: node.string("label") ?? "", preferred: node.string("preferred"),
                    field: node.flag("field")),
                slots: CommandPaletteSlots(node))
        default:
            return nil
        }
    }

    /// A choice menu's choice from its JSON object.
    private static func choice(_ entry: PropValue) -> NChoiceMenuItem<String>? {
        guard let choice = entry.record, let value = choice["value"]?.text else {
            return nil
        }
        return NChoiceMenuItem(
            value: value, label: choice["label"]?.text ?? "", description: choice["description"]?.text)
    }

    /// A menu bar's menu from its JSON object.
    private static func barMenu(_ entry: PropValue) -> NMenuBarMenu? {
        guard let menu = entry.record else {
            return nil
        }
        var items: [PropValue] = []
        if case .list(let list) = menu["items"] {
            items = list
        }
        return NMenuBarMenu(
            label: menu["label"]?.text ?? "", items: menuItems(items), strong: menu["strong"]?.flag ?? false)
    }

    /// Menu items from their JSON objects, whose commands do nothing.
    static func menuItems(_ values: [PropValue]) -> [NMenuItem] {
        values.compactMap { value in
            guard let item = value.record else {
                return nil
            }
            guard let label = item["label"]?.text else {
                return .separator
            }
            let disabled = item["disabled"]?.flag ?? false
            if case .list(let submenu) = item["submenu"] {
                return .submenu(NMenuSubmenu(label: label, submenu: menuItems(submenu), disabled: disabled))
            }
            return .command(
                NMenuCommand(
                    label: label, disabled: disabled, danger: item["danger"]?.flag ?? false,
                    hint: item["hint"]?.text, checked: item["checked"]?.flag, action: {}))
        }
    }

    /// A toast from its JSON object. JSON holds no functions, so its action's `run` does nothing.
    private static func toast(_ value: PropValue) -> NToastItem? {
        guard let item = value.record, let id = item["id"]?.numberValue else {
            return nil
        }
        let link = item["action"]?.record?["label"]?.text
        return NToastItem(
            id: Int(id), kind: item["kind"]?.text.flatMap(NToastItem.Kind.init(rawValue:)) ?? .info,
            title: item["title"]?.text ?? "", detail: item["detail"]?.text,
            action: link.map { NToastAction(label: $0, run: {}) }, source: item["source"]?.text)
    }
}

extension OverlaysNode {
    /// The component, drawn straight into `ScenarioView`'s switch: a view of its own would cost every child a node.
    @MainActor @Erased
    var view: AnyView {
        switch self {
        case .toastHost(let items):
            NToastHost(items: items, ondismiss: { _ in })
        case .windowLayer(let label, let children):
            NWindowLayer(label: label) { ScenarioChildren(nodes: children) }
        case .popover(let props, let trigger, let children):
            NPopover(
                open: .constant(props.open), label: props.label, placement: props.placement, align: props.align,
                width: props.width, padding: props.padding, textSize: props.textSize, layer: props.layer,
                autofocus: props.autofocus
            ) { _, _ in
                ScenarioChildren(nodes: trigger)
            } content: {
                ScenarioChildren(nodes: children)
            }
        case .menu(let props):
            NMenu(
                items: props.items, x: props.x, y: props.y, alignEnd: props.alignEnd, keyboard: props.keyboard,
                label: props.label, onclose: { _, _ in })
        case .menuButton(let props):
            NMenuButton(
                items: props.items, label: props.label, icon: props.icon, text: props.text, alignEnd: props.alignEnd,
                disabled: props.disabled)
        case .choiceMenu(let title, let status, let choices, let value):
            NChoiceMenu(title: title, status: status, choices: choices, value: .constant(value))
        case .menuBar(let menus, let label, let surface):
            NMenuBar(menus: menus, label: label, surface: surface)
        case .crumbPopup(let props):
            NCrumbPopup(
                entries: props.entries, query: .constant(props.query), selected: .constant(props.selected),
                placeholder: props.placeholder, message: props.message, error: props.error, note: props.note,
                label: props.label, anchor: props.anchor, onpick: { _ in })
        case .dialog(let props, let slots):
            Self.drawDialog(props, slots: slots)
        case .commandPalette(let props, let slots):
            Self.drawCommandPalette(props, slots: slots)
        }
    }
}
