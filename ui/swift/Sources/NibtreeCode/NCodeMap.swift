/// The minimap without its view (`src/lib/editor/minimapModel.ts`): which lines it draws, where its slider is, where a
/// click or a drag scrolls to, and the colored pieces of a line. All in lines of the text, so folds and wrapping only
/// shift it a little.
package enum NCodeMap {
    /// Points of a line, and of a letter.
    package static let row = 2.0
    package static let letter = 0.6
    /// Lines painted above and below those that show, so that a scroll moves the picture instead of painting it.
    package static let margin = 100

    package struct Layout: Equatable, Sendable {
        /// The first line that shows, and how many do.
        package let firstLine: Int
        package let lineCount: Int
        /// How much of the first one is out of view.
        package let offset: Double
        package let sliderTop: Double
        package let sliderHeight: Double

        /// A text that fits is drawn whole from the top; a longer one scrolls with the editor, so that both ends meet.
        /// `top` is the line at the top of the editor, also a part of one.
        package init(lineCount: Int, top: Double, visible: Double, height: Double) {
            let lines = Double(max(1, lineCount))
            let whole = lines * row
            let maxTop = max(0, lines - visible)
            let top = min(max(0, top), maxTop)
            let scrolled = whole > height && maxTop > 0 ? top / maxTop * (whole - height) : 0
            firstLine = Int(scrolled / row)
            self.lineCount = min(max(1, lineCount) - firstLine, Int((height / row).rounded(.up)) + 1)
            offset = scrolled - Double(firstLine) * row
            sliderTop = top * row - scrolled
            sliderHeight = max(row * 2, min(visible, lines) * row)
        }

        /// The line under a point.
        package func line(at y: Double, lineCount: Int) -> Int {
            let line = Int(((y + Double(firstLine) * row + offset) / row).rounded(.down))
            return min(max(0, line), max(0, lineCount - 1))
        }

        /// The line a click puts at the top: the clicked one is in the middle then.
        package func top(forClickAt y: Double, lineCount: Int, visible: Double) -> Double {
            let line = line(at: y, lineCount: lineCount)
            return min(max(0, Double(line) - (visible / 2).rounded(.down)), max(0, Double(lineCount) - visible))
        }
    }

    /// The line at the top while the slider is dragged so far from where the drag began. In a long text the slider
    /// runs over the height of the minimap, not that of the text.
    package static func top(
        from start: Double, draggedBy distance: Double, lineCount: Int, visible: Double, height: Double
    ) -> Double {
        let lines = Double(lineCount)
        let maxTop = max(0, lines - visible)
        guard maxTop > 0 else {
            return 0
        }
        let track = min(lines * row, height) - max(row * 2, min(visible, lines) * row)
        let step = track > 0 ? maxTop / track : 1 / row
        return min(max(0, start + distance * step), maxTop)
    }

    // MARK: Painting

    /// The lines a picture holds.
    package struct Painted: Equatable, Sendable {
        package let firstLine: Int
        package let lineCount: Int

        package init(_ layout: Layout, lineCount total: Int, margin: Int = NCodeMap.margin) {
            firstLine = max(0, layout.firstLine - margin)
            lineCount = max(0, min(max(1, total), layout.firstLine + layout.lineCount + margin) - firstLine)
        }

        package func covers(_ layout: Layout) -> Bool {
            layout.firstLine >= firstLine && layout.firstLine + layout.lineCount <= firstLine + lineCount
        }

        /// How far the picture goes up, so that the first line of the layout is at the top.
        package func shift(_ layout: Layout) -> Double {
            Double(layout.firstLine - firstLine) * row + layout.offset
        }
    }

    /// Letters beside each other with one color.
    package struct Run: Equatable, Sendable {
        package var column: Int
        package var length: Int
        package let tone: NCodeInk.Tone

        package init(column: Int, length: Int, tone: NCodeInk.Tone) {
            self.column = column
            self.length = length
            self.tone = tone
        }
    }

    /// Those of a line, without its spaces and up to so many columns.
    package static func runs(_ line: ArraySlice<UInt16>, tones: ArraySlice<NCodeInk.Tone?>, tabSize: Int, columns: Int)
        -> [Run]
    {
        var (runs, column, isApart): ([Run], Int, Bool) = ([], 0, true)
        for (unit, tone) in zip(line, tones) {
            guard column < columns else {
                break
            }
            if unit == 9 || unit == 32 {
                isApart = true
                column += unit == 9 ? tabSize - column % tabSize : 1
                continue
            }
            let tone = tone ?? .plain
            if !isApart, runs.last?.tone == tone {
                runs[runs.count - 1].length += 1
            } else {
                runs.append(Run(column: column, length: 1, tone: tone))
            }
            isApart = false
            column += 1
        }
        return runs
    }
}
