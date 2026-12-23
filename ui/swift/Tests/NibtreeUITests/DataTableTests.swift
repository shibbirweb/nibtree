import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// NDataTable around its list: the columns' places in the header and the rows, plain cells' words, and its size.
@Suite("DataTable")
@MainActor
struct DataTableTests {
    private struct Commit {
        let id: String
        let subject: String
        let files: Int
        let tag: String?
    }

    private let columns = [
        NDataColumn(id: "subject", label: "Subject", width: .fill),
        NDataColumn(id: "files", label: "Files", width: .xsmall),
        NDataColumn(id: "tag", label: "Tag", width: .small),
    ]

    private func commits(_ count: Int) -> [Commit] {
        (0..<count).map { Commit(id: "c\($0)", subject: "Commit \($0)", files: $0, tag: nil) }
    }

    private func look(lead: CGFloat = 0, leads: Bool = false) -> NDataTableLook {
        NDataTableLook(columns: columns, rowHeight: GMRowHeight.relaxed, leadWidth: lead, leads: leads)
    }

    private func height(_ view: some View, room: CGFloat? = nil) -> CGFloat {
        let shown = view.fixedSize(horizontal: false, vertical: room == nil)
        return NSHostingController(rootView: shown).sizeThatFits(in: CGSize(width: 400, height: room ?? 2000)).height
    }

    private func table(_ count: Int, rowHeight: NRowHeight = .relaxed, height: NViewHeight = .fill) -> some View {
        NDataTable(
            columns: columns, rows: commits(count), rowKey: { $0.id }, label: "Commits", rowHeight: rowHeight,
            height: height)
    }

    @Test("named columns include their padding, and fill columns share the rest")
    func tracks() {
        let one = NDataTableColumns.tracks([.fill, .xsmall, .small], paddings: [12, 12, 12], from: 0, room: 400)
        #expect(one.map(\.left) == [0, 208, 290])
        #expect(one.map(\.width) == [208, 82, 110])
        #expect(one.map(\.content) == [12, 220, 302])
        #expect(one.map(\.room) == [196, 70, 98])
        // Each fill column starts from its own padding, as `flex: 1` does.
        let two = NDataTableColumns.tracks([.fill, .fill], paddings: [4, 12], from: 20, room: 216)
        #expect(two.map(\.width) == [104, 112])
        #expect(two.map(\.left) == [20, 124])
    }

    @Test("a fill column shrinks to its padding, and the named ones keep their width")
    func narrow() {
        let tracks = NDataTableColumns.tracks([.fill, .large], paddings: [12, 12], from: 0, room: 100)
        #expect(tracks.map(\.width) == [12, 220])
        #expect(tracks[0].room == 0)
    }

    @Test("after a lead, the first column starts at the same spot in the header and the rows")
    func lead() {
        let look = look(lead: 30, leads: true)
        #expect(look.headerTracks(width: 500)[0].content == 30 + GMSpace.s2)
        #expect(look.rowTracks(width: 500)[0].content == 30 + GMSpace.s2)
        #expect(look.isStrong(0))
        #expect(!look.isStrong(1))
    }

    @Test("without a lead, a row's first column has a cell's padding and is never bold")
    func noLead() {
        let look = look()
        #expect(look.headerTracks(width: 500)[0].content == GMSpace.s2)
        #expect(look.rowTracks(width: 500)[0].content == GMDataTableTokens.cellPaddingLeft)
        #expect(!look.isStrong(0))
    }

    @Test("a plain cell is the row's value under the column's id; a missing or nil one is empty")
    func words() {
        let tagged = Commit(id: "a", subject: "Fix", files: 3, tag: "v1")
        #expect(NDataTableColumns.texts(of: tagged, columns: columns) == ["Fix", "3", "v1"])
        let untagged = Commit(id: "b", subject: "", files: 0, tag: nil)
        #expect(NDataTableColumns.texts(of: untagged, columns: columns) == ["", "0", ""])
        #expect(NDataTableColumns.texts(of: ["subject": "Fix"], columns: columns) == ["Fix", "", ""])
        #expect(NDataTableColumns.texts(of: 7, columns: columns) == ["", "", ""])
    }

    @Test("it is as tall as its header and rows, up to a set height")
    func heights() {
        let header = GMDataTableTokens.headerHeight
        #expect(height(table(3, height: .small)) == header + 3 * GMRowHeight.relaxed)
        #expect(height(table(3, rowHeight: .compact, height: .small)) == header + 3 * GMRowHeight.compact)
        #expect(height(table(40, height: .small)) == header + GMViewHeight.small)
        #expect(height(table(0, height: .small)) == header)
    }

    @Test("it fills its parent, and in a stack gives way to what stands below it")
    func fills() {
        #expect(height(table(2), room: 300) == 300)
        let stack = NStack(gap: .none, grow: true) {
            table(40)
            NRow { NText("below") }
        }
        #expect(height(stack, room: 200) == 200)
    }
}
