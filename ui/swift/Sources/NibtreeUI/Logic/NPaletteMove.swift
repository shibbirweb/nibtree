/// How a key moves the highlight of a palette-like list (ui/web logic/palette.ts `paletteMove`): single steps wrap
/// around, page steps stop at the ends.
enum NPaletteMove {
    /// Rows moved by Page Up and Page Down.
    static let page = 10

    /// The next position among `count` pickable rows; -1 when there is none.
    static func next(from index: Int, count: Int, by step: Int) -> Int {
        guard count > 0 else {
            return -1
        }
        if abs(step) == 1 {
            return (max(0, index) + step + count) % count
        }
        return max(0, min(count - 1, index + step))
    }
}
