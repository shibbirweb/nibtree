import NibtreeUI

/// The Editor group's lines, read from a scenario's lists.
extension EditorNode {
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
