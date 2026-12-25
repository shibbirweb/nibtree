import CoreGraphics
import NibtreeTokens
import NibtreeUI

extension OverlaysNode {
    /// A CrumbPopup scenario's props, read in `OverlaysNode`'s init.
    struct CrumbPopupProps: Sendable {
        let entries: [NCrumbEntry]
        let query: String
        let selected: Int
        let placeholder: String
        let message: String
        let error: Bool
        let note: String
        let label: String
        let anchor: CGRect?
    }

    /// The crumb's box in the frame: `{ left, top, width, height }`.
    static func box(_ record: [String: PropValue]) -> CGRect {
        let side = { (name: String) in record[name]?.numberValue ?? 0 }
        return CGRect(x: side("left"), y: side("top"), width: side("width"), height: side("height"))
    }

    /// An entry from its JSON object; `fileIcon: null` is the plain file icon.
    static func crumbEntry(_ value: PropValue) -> NCrumbEntry? {
        guard let entry = value.record, let id = entry["id"]?.text else {
            return nil
        }
        let name = entry["name"]?.text ?? ""
        let ranges = matches(entry["ranges"])
        let tone = entry["tone"]?.text.flatMap(NCrumbEntry.Tone.init(rawValue:))
        let folder = entry["folder"]?.flag ?? false
        let title = entry["title"]?.text
        if let fileIcon = entry["fileIcon"] {
            let words = fileIcon.record?.compactMapValues { $0.text }
            return NCrumbEntry(
                id: id, name: name, ranges: ranges, fileIcon: words.flatMap { ActionsNode.fileIconView($0) },
                tone: tone, folder: folder, title: title)
        }
        return NCrumbEntry(
            id: id, name: name, ranges: ranges, icon: entry["icon"]?.text.flatMap(GMIconName.init), tone: tone,
            folder: folder, title: title)
    }

    /// Match ranges written as `[[start, end], ...]`.
    private static func matches(_ value: PropValue?) -> [Range<Int>] {
        guard case .list(let pairs)? = value else {
            return []
        }
        return pairs.compactMap { pair in
            guard case .list(let ends) = pair, ends.count == 2, let start = ends[0].numberValue,
                let end = ends[1].numberValue
            else {
                return nil
            }
            return Int(start)..<Int(max(start, end))
        }
    }
}
