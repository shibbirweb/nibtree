import NibtreeTokens

/// An entry of an `NCrumbPopup`: a folder or a file, its icon and its name in its git color. `ranges` are the name's
/// matched characters, [start, end) in UTF-16 units like the web's string indices. `title` is the row's tooltip.
public struct NCrumbEntry: Identifiable, Sendable {
    /// What colors the name: a file's git state, or `search` for a folder that only leads to matches.
    public enum Tone: String, CaseIterable, Sendable {
        case modified, added, conflict, deleted, ignored, search
    }

    public let id: String
    public let name: String
    public let ranges: [Range<Int>]
    public let lead: NCrumb.Lead?
    public let tone: Tone?
    /// A folder gets a chevron at the end.
    public let folder: Bool
    public let title: String?

    public init(
        id: String, name: String, ranges: [Range<Int>] = [], icon: GMIconName? = nil, tone: Tone? = nil,
        folder: Bool = false, title: String? = nil
    ) {
        self.id = id
        self.name = name
        self.ranges = ranges
        lead = icon.map { .icon($0) }
        self.tone = tone
        self.folder = folder
        self.title = title
    }

    /// With a file type icon; nil is the plain file icon.
    public init(
        id: String, name: String, ranges: [Range<Int>] = [], fileIcon: NFileIconView?, tone: Tone? = nil,
        folder: Bool = false, title: String? = nil
    ) {
        self.id = id
        self.name = name
        self.ranges = ranges
        lead = .file(fileIcon)
        self.tone = tone
        self.folder = folder
        self.title = title
    }

    var nameTone: GMColorToken {
        switch tone {
        case .modified?: .accent
        case .added?: .success
        case .conflict?, .deleted?: .danger
        case .ignored?: .textFaint
        case .search?: .textDim
        case nil: .text
        }
    }

    var iconTone: GMColorToken { tone == .ignored ? .textFaint : .textDim }
}
