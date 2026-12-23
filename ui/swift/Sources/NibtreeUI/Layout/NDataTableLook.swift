import NibtreeTokens
import SwiftUI

/// How a data table's words read in one column.
struct NDataTextStyle: Sendable {
    let font: NTypography.FontKey
    let strong: NTypography.FontKey
    let line: NLineBox
    let tone: GMColorToken

    @MainActor
    init(size: CGFloat, mono: Bool = false, tone: GMColorToken) {
        font = NTypography.FontKey(GMTextStyles.body, size: size, mono: mono)
        strong = NTypography.FontKey(GMTextStyles.body, size: size, weight: GMFontWeight.semibold, mono: mono)
        line = NTextMetrics.lineBox(font, lineHeight: nil)
        self.tone = tone
    }
}

/// A data table's sizes, and how it draws its header and its rows, from DataTable.svelte's rules.
struct NDataTableLook: Sendable {
    /// The header's `1px solid` line at its bottom.
    static let line: CGFloat = 1

    let columns: [NDataColumn]
    let rowHeight: CGFloat
    /// The lead column's width; the header keeps it free even when no row draws a lead.
    let leadWidth: CGFloat
    /// Whether the rows have a lead column.
    let leads: Bool
    let header: NDataTextStyle
    /// The words' style in each column.
    let cells: [NDataTextStyle]

    @MainActor
    init(columns: [NDataColumn], rowHeight: CGFloat, leadWidth: CGFloat, leads: Bool) {
        self.columns = columns
        self.rowHeight = rowHeight
        self.leadWidth = max(0, leadWidth)
        self.leads = leads
        header = NDataTextStyle(size: GMFontSize.compact, tone: .textDim)
        cells = columns.map { column in
            NDataTextStyle(
                size: column.small ? GMFontSize.compact : GMTextStyles.body.size, mono: column.mono,
                tone: (column.tone ?? .default).token)
        }
    }

    // MARK: Sizes

    /// The header's columns in a table `width` points wide. A first `fill` column starts after the lead's room.
    func headerTracks(width: CGFloat) -> [NDataTrack] {
        tracks(first: leadWidth + GMSpace.s2, from: 0, room: width - GMDataTableTokens.headerPaddingRight)
    }

    /// A row's columns. Only after a lead does a first `fill` column start closer (`.row .first-fill`).
    func rowTracks(width: CGFloat) -> [NDataTrack] {
        let lead = leads ? leadWidth : 0
        return tracks(
            first: leads ? GMSpace.s2 : GMDataTableTokens.cellPaddingLeft, from: lead,
            room: width - lead - GMDataTableTokens.rowPaddingRight)
    }

    private func tracks(first: CGFloat, from left: CGFloat, room: CGFloat) -> [NDataTrack] {
        let paddings = columns.indices.map { index in
            index == 0 && columns[index].width == .fill ? first : GMDataTableTokens.cellPaddingLeft
        }
        return NDataTableColumns.tracks(columns.map(\.width), paddings: paddings, from: left, room: room)
    }

    /// The least width of a row, for a table no width is offered to.
    var leastWidth: CGFloat {
        (rowTracks(width: 0).last.map { $0.left + $0.width } ?? 0) + GMDataTableTokens.rowPaddingRight
    }

    /// Whether a column's words are bold in a `strong` row: the first one, when it fills the row after a lead.
    func isStrong(_ column: Int) -> Bool {
        column == 0 && leads && columns[column].width == .fill
    }

    // MARK: Drawing

    /// The header: its background, the line at its bottom and the labels, centered over the line.
    @MainActor
    func drawHeader(size: CGSize, origin: CGPoint, palette: Palette, scale: CGFloat, in cg: CGContext) {
        cg.setFillColor(palette.cgColor(.panelAlt))
        cg.fill(CGRect(origin: .zero, size: size))
        cg.setFillColor(palette.cgColor(.border))
        cg.fill(CGRect(x: 0, y: size.height - Self.line, width: size.width, height: Self.line))
        let shift = Self.shift(origin, scale: scale)
        for (column, track) in zip(columns, headerTracks(width: size.width)) where !column.label.isEmpty {
            // A long label wraps, as the web's does.
            let layout = NTextEngine.layout(
                column.label, font: header.font, kerning: 0, tabular: false, truncate: false, width: track.room)
            draw(
                layout, style: header, track: track, height: size.height - Self.line, shift: shift, palette: palette,
                scale: scale, in: cg)
        }
    }

    /// A row's color, and its words when the table has no `cell`. A named column shortens long words with an ellipsis;
    /// a `fill` column cuts them off, as text in a flex box is.
    @MainActor
    func drawRow(
        _ texts: [String], fill: GMColorToken, strong: Bool, size: CGSize, origin: CGPoint, palette: Palette,
        scale: CGFloat, in cg: CGContext
    ) {
        cg.setFillColor(palette.cgColor(fill))
        cg.fill(CGRect(origin: .zero, size: size))
        guard !texts.isEmpty else {
            return
        }
        let shift = Self.shift(origin, scale: scale)
        let tracks = rowTracks(width: size.width)
        for index in columns.indices where !texts[index].isEmpty {
            let named = columns[index].width != .fill
            let style = cells[index]
            let layout = NTextEngine.layout(
                texts[index], font: strong && isStrong(index) ? style.strong : style.font, kerning: 0, tabular: false,
                truncate: named, width: named ? tracks[index].room : nil)
            draw(
                layout, style: style, track: tracks[index], height: size.height, shift: shift, palette: palette,
                scale: scale, in: cg)
        }
    }

    /// Words at the start of a column's room, centered in `height`, and cut at the column's edges.
    @MainActor
    private func draw(
        _ layout: NTextEngine.Layout, style: NDataTextStyle, track: NDataTrack, height: CGFloat, shift: CGSize,
        palette: Palette, scale: CGFloat, in cg: CGContext
    ) {
        let y = (height - CGFloat(layout.lines.count) * style.line.height) / 2 + shift.height
        cg.saveGState()
        if layout.width > track.room {
            cg.clip(to: CGRect(x: track.left + shift.width, y: 0, width: track.width, height: height))
        }
        cg.translateBy(x: track.content + shift.width, y: y)
        NTextEngine.draw(
            layout, line: style.line, color: palette.cgColor(style.tone), strike: nil, scale: scale, in: cg, phase: y)
        cg.restoreGState()
    }

    /// What SwiftUI's rounding to device pixels took from a canvas's place; WebKit draws text at the exact spot.
    private static func shift(_ origin: CGPoint, scale: CGFloat) -> CGSize {
        CGSize(
            width: origin.x - (origin.x * scale).rounded() / scale,
            height: origin.y - (origin.y * scale).rounded() / scale)
    }
}
