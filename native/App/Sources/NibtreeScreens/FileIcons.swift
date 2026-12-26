import Foundation
import NibtreeKit
import NibtreeTokens
import NibtreeUI
import SwiftUI

/// The icons of files by their type, one set for the whole app (Settings > Appearance > File icons).
@MainActor
public enum FileIcons {
    /// The sets' copy in the app; nil for a program that runs outside of its bundle.
    public static let bundled: URL? = {
        let folder = Bundle.main.resourceURL?.appendingPathComponent("file-icons", isDirectory: true)
        return folder.flatMap { hasSets($0) ? $0 : nil }
    }()

    /// `static/file-icons` of the repository, for the tests and the pictures.
    private static let repository = (0..<5)
        .reduce(URL(fileURLWithPath: #filePath)) { url, _ in url.deletingLastPathComponent() }
        .appendingPathComponent("static/file-icons", isDirectory: true)

    static let folder = bundled ?? repository

    public static let store: FileIconStore = {
        let store = FileIconStore(folder: folder)
        store.didLeaveSet = { NFileIcon.forgetPictures() }
        return store
    }()

    private static func hasSets(_ folder: URL) -> Bool {
        ["minimal", "material"].allSatisfy { set in
            FileManager.default.fileExists(atPath: folder.appendingPathComponent("\(set)/map.json").path)
        }
    }

    /// Nil shows the plain file icon, or nothing in lists that have none.
    static func view(for fileName: String, in colorScheme: ColorScheme) -> NFileIconView? {
        store.icon(for: fileName, isLight: colorScheme == .light).map { view(of: $0) }
    }

    static func view(of icon: FileIcon) -> NFileIconView {
        let picture = folder.appendingPathComponent(icon.path)
        switch icon {
        case .picture: return .image(picture)
        case .glyph(_, let tone): return .mask(picture, tone: GMColorToken(rawValue: tone.token) ?? .textDim)
        }
    }
}
