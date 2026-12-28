import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// Breadcrumbs.svelte's `font: inherit`, and the box of a bar on its own.
@Suite("Breadcrumbs")
@MainActor
struct BreadcrumbsTests {
    private let crumbs = [
        NCrumb("git-merger", icon: .folderGit, kind: .repo), NCrumb("components"),
        NCrumb("Breadcrumbs.svelte", fileIcon: nil, kind: .file),
    ]

    @Test("on its own the words have the body's size, in a file toolbar that of the bar, and the file stays bold")
    func size() {
        let look = NBreadcrumbsLook(crumbs: crumbs, open: 1, boxed: false)
        #expect(look.names.map(\.font.size) == [CGFloat](repeating: NTypography.uiSize, count: 3))
        #expect(look.sized(nil).names.map(\.font.size) == look.names.map(\.font.size))
        let inBar = look.sized(NToolbarLook(variant: .file, placement: .top).textSize)
        #expect(inBar.names.map(\.font.size) == [CGFloat](repeating: GMFontSize.small, count: 3))
        #expect(inBar.names.map(\.font.weight) == look.names.map(\.font.weight))
        #expect(inBar.open == 1 && inBar.placed === look.placed)
    }

    @Test("a crumb's least width follows the size of its words")
    func leastWidth() {
        let look = NBreadcrumbsLook(crumbs: crumbs, open: nil, boxed: false)
        #expect(look.sized(GMFontSize.small).bases().least[1] == 1.4 * GMFontSize.small)
        #expect(look.bases().least[1] == 1.4 * NTypography.uiSize)
    }

    @Test("a floating bar keeps its own size")
    func floating() {
        let look = NBreadcrumbsLook(crumbs: crumbs, open: nil, boxed: true).sized(20)
        #expect(look.names.map(\.font.size) == [CGFloat](repeating: GMFontSize.small, count: 3))
    }
}
