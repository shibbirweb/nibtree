import NibtreeKit
import NibtreeUI
import SwiftUI

/// Welcome > Learn: the documentation, the shortcuts and what is new (`src/lib/views/welcome/WelcomeLearn.svelte`).
/// What's New comes with part 63: until then a click does nothing.
struct WelcomeLearn: View {
    let chrome: WindowChrome
    let openLink: @MainActor (HelpLink) -> Void

    var body: some View {
        WelcomePageFrame(page: .learn) {
            NStack(gap: .sm) {
                NResourceLink(
                    icon: .book, title: "Documentation", description: "A guide to every feature, on the GitHub wiki."
                ) {
                    openLink(.docs)
                }
                NResourceLink(
                    icon: .keyboard, title: "Keyboard Shortcuts",
                    description: "Every key, grouped by menu, with a filter."
                ) {
                    chrome.isShortcutsOpen = true
                }
                NResourceLink(icon: .bell, title: "What's New", description: "The changes in this version.") {}
            }
        }
    }
}

/// A page of settings or links under its title, no wider than reads well. In a small window it scrolls, where the
/// current app cuts it off.
struct WelcomePageFrame<Content: View>: View {
    let page: WelcomePage
    @ViewBuilder let content: Content

    var body: some View {
        NStack(gap: .none, grow: true, scroll: .y) {
            NStack(gap: .xl, paddingX: .xxl, paddingY: .xxl, maxWidth: .page) {
                NText(page.title, variant: .pageTitle)
                content
            }
        }
    }
}
