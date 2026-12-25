import NibtreeUI

/// The Editor group's lines, read from a scenario's lists, and the props of its first components.
extension EditorNode {
    struct FontSampleProps: Sendable {
        let lines: [NSampleLine]
        let label: String
        let variant: NFontSample.Variant
        let fontFamily: String?
        let fontSize, letterSpacing, lineHeight: Double?
        let fontWeight, boldWeight: Int?
        let ligatures: Bool
    }

    struct MergeStackFrameProps: Sendable {
        let label: String
        let labels: NMergeLabels
        let fileName: String
        let topHeight, ratio: Double
    }

    /// A text prop, or its list of lines when it is too long for one line of JSON.
    static func text(_ node: ScenarioNode, _ name: String) -> String {
        node.string(name) ?? (node.list(name) ?? []).compactMap(\.text).joined(separator: "\n")
    }

    static func sampleLine(_ value: PropValue) -> NSampleLine {
        let line = value.record ?? [:]
        var parts: [NSamplePart] = []
        if case .list(let values) = line["parts"] {
            parts = values.map { value in
                let part = value.record ?? [:]
                return NSamplePart(part["text"]?.text ?? "", dim: isOn(part["dim"]), bold: isOn(part["bold"]))
            }
        }
        return NSampleLine(line["text"]?.text ?? "", dim: isOn(line["dim"]), parts: parts)
    }

    static func patchLine(_ value: PropValue) -> NPatchLine {
        let line = value.record ?? [:]
        return NPatchLine(line["kind"]?.text.flatMap(NPatchLine.Kind.init) ?? .context, line["text"]?.text ?? "")
    }

    private static func isOn(_ value: PropValue?) -> Bool {
        if case .bool(let flag) = value {
            return flag
        }
        return false
    }
}
