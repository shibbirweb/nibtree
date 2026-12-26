import Foundation

/// The project's pages that ask for something (`src/lib/update/releases.ts`).
public enum ProjectLinks {
    public static let repository = "https://github.com/shibbirweb/nibtree"

    /// A new issue from the bug form, with the app's version and the system filled in.
    public static func bugReport(version: String?, system: String) -> String {
        var fields: [(name: String, value: String)] = [("template", "bug_report.yml"), ("labels", "bug")]
        if let version, !version.isEmpty {
            fields.append(("version", version))
        }
        return newIssue(fields + [("platform", system)])
    }

    public static var featureRequest: String {
        newIssue([("template", "feature_request.yml"), ("labels", "enhancement")])
    }

    private static func newIssue(_ fields: [(name: String, value: String)]) -> String {
        // Whatever else a version may hold is written as its code, "+" too, which would be read as a space.
        let plain = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._")
        let query = fields.map { field in
            "\(field.name)=\(field.value.addingPercentEncoding(withAllowedCharacters: plain) ?? "")"
        }
        return "\(repository)/issues/new?\(query.joined(separator: "&"))"
    }

    /// "macOS 15.4.1", or "macOS 15.4" without a patch, as macOS says it itself.
    public static func system(_ version: OperatingSystemVersion) -> String {
        let patch = version.patchVersion > 0 ? ".\(version.patchVersion)" : ""
        return "macOS \(version.majorVersion).\(version.minorVersion)\(patch)"
    }
}
