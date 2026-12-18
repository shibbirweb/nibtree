import NibtreeTokens

/// What a command palette row shows: the Swift side of ui/web `logic/palette.ts` `PaletteItem`. One shape covers Go to
/// File, Recent Files, commands, symbols, the outline and the help rows. Ranges are [start, end) in UTF-16 units, like
/// the web's string indices. The web's `fileIcon: null` (the plain file icon) is `icon: .file` here.
public struct NPaletteItem: Sendable {
    /// A file's git state, which colors its name.
    public enum Tone: String, CaseIterable, Sendable {
        case added, modified, conflict, deleted
    }

    /// A symbol kind badge instead of an icon; its `title` is the caller's tooltip.
    public struct Badge: Sendable {
        public let letter: String
        public let tone: NSymbolBadge.Tone
        public let title: String?

        public init(letter: String, tone: NSymbolBadge.Tone, title: String? = nil) {
            self.letter = letter
            self.tone = tone
            self.title = title
        }
    }

    public let id: String
    public let title: String
    /// Matched character ranges in `title`, drawn bold.
    public let ranges: [Range<Int>]
    public let icon: GMIconName?
    /// A file type icon instead of `icon`.
    public let fileIcon: NFileIconView?
    public let badge: Badge?
    /// A command's group, dim before its title ("Git: Pull").
    public let category: String?
    public let categoryRanges: [Range<Int>]
    /// Levels of indent in an outline.
    public let depth: Int
    /// A symbol's container, dim after the title ("in Cart").
    public let container: String?
    public let detail: String?
    public let folder: String?
    public let folderRanges: [Range<Int>]
    /// The row's tooltip, such as a file's full path.
    public let tooltip: String?
    public let keys: String?
    /// A help row's prefix key, such as ">" for commands; empty shows "...".
    public let prefix: String?
    public let section: String?
    /// A command that is on, with a check after its title.
    public let checked: Bool
    public let disabled: Bool
    /// Why a disabled command cannot run, shown in italics.
    public let reason: String?
    public let tone: Tone?
    /// A file with unsaved changes: a dot after its name.
    public let dirty: Bool

    public init(
        id: String, title: String, ranges: [Range<Int>] = [], icon: GMIconName? = nil, fileIcon: NFileIconView? = nil,
        badge: Badge? = nil, category: String? = nil, categoryRanges: [Range<Int>] = [], depth: Int = 0,
        container: String? = nil, detail: String? = nil, folder: String? = nil, folderRanges: [Range<Int>] = [],
        tooltip: String? = nil, keys: String? = nil, prefix: String? = nil, section: String? = nil,
        checked: Bool = false, disabled: Bool = false, reason: String? = nil, tone: Tone? = nil, dirty: Bool = false
    ) {
        self.id = id
        self.title = title
        self.ranges = ranges
        self.icon = icon
        self.fileIcon = fileIcon
        self.badge = badge
        self.category = category
        self.categoryRanges = categoryRanges
        self.depth = depth
        self.container = container
        self.detail = detail
        self.folder = folder
        self.folderRanges = folderRanges
        self.tooltip = tooltip
        self.keys = keys
        self.prefix = prefix
        self.section = section
        self.checked = checked
        self.disabled = disabled
        self.reason = reason
        self.tone = tone
        self.dirty = dirty
    }

    /// The row's tooltip: why it cannot run when disabled, else its own.
    public var help: String? { disabled ? reason : tooltip }
}
