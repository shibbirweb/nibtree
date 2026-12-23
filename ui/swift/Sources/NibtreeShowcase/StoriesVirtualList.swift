import NibtreeUI
import SwiftUI

/// The web story's 100,000 commits, with buttons that bring a far row to the middle and scroll from outside.
struct VirtualListStory: View {
    private static let commits = Array(0..<100_000)

    @State private var kept: Int?
    @State private var list = NVirtualListControl()

    /// The web story's made up hash: seven hex digits from the commit's number.
    private static func hash(_ index: Int) -> String {
        let digits = String(String(index * 2_654_435_761, radix: 16).suffix(7))
        return String(repeating: "0", count: 7 - digits.count) + digits
    }

    var body: some View {
        NStack(gap: .md) {
            NText("100,000 rows; only the ones in view are drawn.", tone: .dim)
            NStack(direction: .row, gap: .sm) {
                NButton("Show commit 50,000") { kept = 49_999 }
                NButton("Show the last commit") { kept = Self.commits.count - 1 }
                NButton("Back to the top") {
                    kept = nil
                    list.scroll(to: 0)
                }
            }
            NVirtualList(
                items: Self.commits, label: "Commits", keepInView: kept, reveal: .center, height: .medium
            ) { index, _ in
                NStack(direction: .row, gap: .md, padding: .xs, align: .center) {
                    NText(Self.hash(index), tone: .dim, size: .small, mono: true)
                    NText("Commit number \(index + 1)", truncate: true)
                }
            }
            .control(list)
        }
    }
}
