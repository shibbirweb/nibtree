import Foundation

/// Where a Markdown file's links and images resolve from: ui/web `LinkContext` (markdown/links.ts).
public struct NLinkContext {
    /// Absolute path of the Markdown file.
    public var documentPath: String
    /// Where links starting with "/" are resolved: the repository (or folder) root, like on GitHub.
    public var rootPath: String
    /// The absolute path is inside a workspace folder.
    public var isInWorkspace: (String) -> Bool

    public init(documentPath: String, rootPath: String, isInWorkspace: @escaping (String) -> Bool) {
        self.documentPath = documentPath
        self.rootPath = rootPath
        self.isInWorkspace = isInWorkspace
    }
}

/// What a click on a link of a preview should open.
public enum NLinkTarget: Equatable, Sendable {
    case external(url: String)
    /// A heading in the page itself. The preview scrolls to it; the app never gets one.
    case anchor(id: String)
    case file(filePath: String, anchor: String?)
    /// Nothing to open: an address that runs code, a folder, or a file outside the workspace.
    case blocked
}

/// What an image of a preview shows.
enum NImageSource: Equatable {
    case data(url: String)
    case remote(url: String)
    case local(filePath: String)
    case blocked(reason: String)
}

/// What a link or an image in a preview points at: a port of ui/web's markdown/links.ts.
enum NMarkdownTargets {
    /// Ids of headings and of ids in raw HTML get this prefix, like on GitHub.
    static let idPrefix = "user-content-"

    private static let schemes = NPattern("^[a-z][a-z0-9+.-]*:")
    private static let picture = NPattern("^data:image/(?:png|jpeg|gif|webp|svg\\+xml)[;,]")
    private static let pictures: Set<String> = ["png", "jpg", "jpeg", "gif", "svg", "webp"]

    static func link(_ address: String, _ context: NLinkContext) -> NLinkTarget {
        let address = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if address.isEmpty {
            return .blocked
        }
        if address.hasPrefix("#") {
            return .anchor(id: decoded(String(address.dropFirst())))
        }
        if address.hasPrefix("//") {
            return .external(url: "https:" + address)
        }
        if let scheme = schemeName(address) {
            // javascript:, data:, file: and anything else never open.
            return ["http", "https", "mailto"].contains(scheme) ? .external(url: address) : .blocked
        }
        let (path, anchor) = split(address)
        if path.isEmpty {
            return anchor.map { NLinkTarget.anchor(id: $0) } ?? .blocked
        }
        // A folder has no editor tab to open.
        if path.hasSuffix("/") {
            return .blocked
        }
        let filePath = resolved(path, context)
        return context.isInWorkspace(filePath) ? .file(filePath: filePath, anchor: anchor) : .blocked
    }

    static func image(_ address: String, _ context: NLinkContext) -> NImageSource {
        let address = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if address.isEmpty {
            return .blocked(reason: "No image path")
        }
        if picture.matches(address) {
            return .data(url: address)
        }
        if address.hasPrefix("//") {
            return .remote(url: "https:" + address)
        }
        if let scheme = schemeName(address) {
            let isRemote = scheme == "http" || scheme == "https"
            return isRemote ? .remote(url: address) : .blocked(reason: "Image not shown")
        }
        let path = split(address).path
        if path.isEmpty {
            return .blocked(reason: "No image path")
        }
        let filePath = resolved(path, context)
        if !context.isInWorkspace(filePath) {
            return .blocked(reason: "Image outside the workspace")
        }
        return isPicture(filePath) ? .local(filePath: filePath) : .blocked(reason: "Unsupported image type")
    }

    /// The ids an `#anchor` may be written as in the page.
    static func ids(_ anchor: String) -> [String] {
        [anchor.hasPrefix(idPrefix) ? anchor : idPrefix + anchor, idPrefix + anchor.lowercased()]
    }

    // MARK: Paths

    static func isPicture(_ filePath: String) -> Bool {
        let name = filePath.split(separator: "/").last ?? ""
        guard let dot = name.lastIndex(of: "."), dot > name.startIndex else {
            return false
        }
        return pictures.contains(name[name.index(after: dot)...].lowercased())
    }

    private static func schemeName(_ address: String) -> String? {
        schemes.first(address).map { (address as NSString).substring(with: $0).dropLast().lowercased() }
    }

    private static func decoded(_ text: String) -> String {
        text.removingPercentEncoding ?? text
    }

    /// "path?query#anchor" as the decoded path and the anchor.
    private static func split(_ address: String) -> (path: String, anchor: String?) {
        let parts = address.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)
        let path = parts[0].prefix { $0 != "?" }
        let anchor = parts.count > 1 && !parts[1].isEmpty ? decoded(String(parts[1])) : nil
        return (decoded(String(path)), anchor)
    }

    /// The absolute path of a local link: from the document, or "/x" from the root unless it is already in the
    /// workspace.
    private static func resolved(_ path: String, _ context: NLinkContext) -> String {
        if path.hasPrefix("/") {
            let absolute = normalized(path)
            return context.isInWorkspace(absolute) ? absolute : normalized(context.rootPath + path)
        }
        let folder = context.documentPath.lastIndex(of: "/").map { String(context.documentPath[..<$0]) } ?? ""
        return normalized(folder + "/" + path)
    }

    /// Without ".", ".." and repeated slashes; ".." never goes above "/".
    static func normalized(_ path: String) -> String {
        var parts: [Substring] = []
        for part in path.split(separator: "/") where part != "." {
            if part == ".." {
                _ = parts.popLast()
            } else {
                parts.append(part)
            }
        }
        return "/" + parts.joined(separator: "/")
    }
}
