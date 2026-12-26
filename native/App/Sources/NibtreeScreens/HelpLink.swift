import AppKit
import NibtreeKit

/// Pages of the project that a command or a button opens in the browser (`src/lib/update/releases.ts`).
enum HelpLink: CaseIterable, Sendable {
    case star, releaseNotes, docs, shortcuts, reportBug, requestFeature

    /// Shows a page in the browser; false when it cannot. A test puts its own here, so that none opens a browser.
    @MainActor static var show: @MainActor (URL) -> Bool = { NSWorkspace.shared.open($0) }

    var address: String {
        switch self {
        case .star: ProjectLinks.repository
        case .releaseNotes: "\(ProjectLinks.repository)/releases"
        case .docs: "\(ProjectLinks.repository)/wiki"
        case .shortcuts: "\(ProjectLinks.repository)/wiki/Keyboard-Shortcuts"
        case .reportBug:
            ProjectLinks.bugReport(
                version: AppInfo.version(in: Bundle.main.infoDictionary),
                system: ProjectLinks.system(ProcessInfo.processInfo.operatingSystemVersion))
        case .requestFeature: ProjectLinks.featureRequest
        }
    }

    @MainActor
    @discardableResult
    func open() -> Bool {
        URL(string: address).map { Self.show($0) } ?? false
    }

    static let commands: [CommandId: HelpLink] = [
        .helpDocs: .docs, .helpReleaseNotes: .releaseNotes, .helpStar: .star, .helpReportBug: .reportBug,
        .helpRequestFeature: .requestFeature,
    ]
}
