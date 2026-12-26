import Foundation
import NibtreeKit
import NibtreeUI
import SwiftUI

/// What the welcome screen shows of itself. Not saved: it opens on Projects each time.
@MainActor
@Observable
public final class WelcomeState {
    public var page = WelcomePage.projects
    public private(set) var query = ""
    /// The picked project's row, which the keys and the pointer share.
    var selected = 0

    /// What the search field holds. A new search starts at the top.
    public func search(_ text: String) {
        if text != query {
            query = text
            selected = 0
        }
    }

    func reset() {
        page = .projects
        query = ""
        selected = 0
    }
}

/// The window while no folder is open (`src/lib/views/Welcome.svelte`): a sidebar with Projects, Customize and Learn,
/// and the page beside it. Folders and workspace files can be dropped on it, which the current app does not take.
/// Settings has nothing to open before part 52: a click does nothing.
struct WelcomeScreen: View {
    let store: WorkspaceStore
    let settings: SettingsStore
    let chrome: WindowChrome
    let messages: WindowMessages
    /// Something lies over the screen.
    let isCovered: Bool
    let perform: @MainActor (HeaderMenuItem.Action) -> Void
    let openLink: @MainActor (HelpLink) -> Void

    static let links: [(link: HelpLink, item: NSideNavItem)] = [
        (.star, NSideNavItem(id: "star", label: "Star on GitHub", icon: .star)),
        (.reportBug, NSideNavItem(id: "bug", label: "Report a Bug", icon: .bug)),
        (.requestFeature, NSideNavItem(id: "feature", label: "Request a Feature", icon: .lightbulb)),
    ]

    var body: some View {
        WelcomeFrame(chrome: chrome) {
            WindowBanners(store: store, settings: settings)
            NStack(direction: .row, gap: .none, grow: true) {
                sidebar
                page
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(chrome.welcome.page.title)
            }
        }
        .dropDestination(for: URL.self) { urls, _ in open(dropped: urls) }
        .onDisappear { chrome.welcome.reset() }
    }

    @ViewBuilder
    private var page: some View {
        switch chrome.welcome.page {
        case .projects:
            WelcomeProjects(
                settings: settings, chrome: chrome, messages: messages, isCovered: isCovered, perform: perform)
        case .customize:
            WelcomeCustomize(settings: settings)
        case .learn:
            WelcomeLearn(chrome: chrome, openLink: openLink)
        }
    }

    private var sidebar: some View {
        NPane(label: "Welcome", line: .soft) {
            NStack(gap: .xxl, paddingX: .lg, paddingY: .xl, grow: true) {
                NStack(direction: .row, gap: .lg, paddingX: .mdPlus, align: .center) {
                    NLogo()
                    NStack(gap: .xxs) {
                        NText("Nibtree", variant: .heading)
                        NText(AppInfo.version(in: Bundle.main.infoDictionary), tone: .dim, size: .small)
                    }
                }
                NSideNav(
                    items: WelcomePage.allCases.map { NSideNavItem(id: $0.rawValue, label: $0.title) },
                    active: activePage, label: "Welcome sections", variant: .large)
                NSpacer()
                NStack(gap: .mdPlus) {
                    NSideNav(
                        items: Self.links.map { $0.item }, active: .constant(nil), label: "Links", variant: .links,
                        onSelect: { follow($0) })
                    NDivider(strong: false)
                    NStack(paddingX: .sm) {
                        NIconButton(
                            icon: .settings, label: "Settings", iconSize: .regular, size: .large, action: {})
                    }
                }
            }
        }
    }

    private var activePage: Binding<String?> {
        Binding { [chrome] in
            chrome.welcome.page.rawValue
        } set: { [chrome] pageId in
            if let page = pageId.flatMap({ WelcomePage(rawValue: $0) }) {
                chrome.welcome.page = page
            }
        }
    }

    private func follow(_ linkId: String) {
        if let found = Self.links.first(where: { $0.item.id == linkId }) {
            openLink(found.link)
        }
    }

    // MARK: Dropped folders

    /// Whether anything was a file or a folder.
    private func open(dropped urls: [URL]) -> Bool {
        let paths = urls.filter(\.isFileURL).map(\.path)
        guard !paths.isEmpty, !isCovered else {
            return false
        }
        let isFolder = { (path: String) -> Bool in
            var isDirectory: ObjCBool = false
            return FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) && isDirectory.boolValue
        }
        Self.open(
            DroppedItems(folderPaths: paths.filter(isFolder), filePaths: paths.filter { !isFolder($0) }),
            messages: messages, perform: perform)
        return true
    }

    static func open(
        _ items: DroppedItems, messages: WindowMessages, perform: @MainActor (HeaderMenuItem.Action) -> Void
    ) {
        if let content = items.content {
            perform(.openRecent(content))
        }
        if let refusal = items.refusal {
            messages.show(.warning, refusal)
        }
    }
}

/// The window without a folder, with a strip at its top that holds the window's own buttons and moves the window.
struct WelcomeFrame<Content: View>: View {
    let chrome: WindowChrome
    @ViewBuilder let content: Content

    var body: some View {
        NStack(gap: .none, surface: .panel) {
            if chrome.controlsInBar {
                NAppHeader(look: .rounded, windowControls: true, start: { EmptyView() })
            }
            content
        }
        .windowHeight()
    }
}
