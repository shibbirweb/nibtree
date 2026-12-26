/// How a file indents: with tabs, or with so many spaces.
public struct IndentStyle: Hashable, Sendable {
    public var usesTabs = false
    /// Spaces for a level, or how wide a tab is.
    public var size = 4
    /// Read from the file and not from the settings.
    public var isDetected = false

    /// Lines read from the top of a file (`src/lib/editor/indentDetect.ts`).
    static let mostLines = 10_000
    /// A wider step is alignment, not a level.
    private static let widestStep = 8

    init(usesTabs: Bool = false, size: Int = 4, isDetected: Bool = false) {
        self.usesTabs = usesTabs
        self.size = size
        self.isDetected = isDetected
    }

    /// What an editor indents with. With Detect Indentation on a file says it itself, when it has something to follow.
    init(of text: String, _ preferences: Preferences) {
        let tabSize = preferences[Preferences.tabSize]
        let found = preferences[Preferences.detectIndentation] ? Self.detected(in: text) : nil
        self = found.map { IndentStyle(usesTabs: $0.usesTabs, size: $0.size ?? tabSize, isDetected: true) }
            ?? IndentStyle(size: tabSize)
    }

    /// Tabs when more lines start with one than with spaces, else the step by which the lines go deeper most often;
    /// of two the smaller. Steps of one space, as before the stars of a comment, and lines that mix both do not count.
    /// `size` is nil for tabs.
    static func detected(in text: String, mostLines: Int = IndentStyle.mostLines) -> (usesTabs: Bool, size: Int?)? {
        var (tabLines, spaceLines) = (0, 0)
        var steps: [Int: Int] = [:]
        // The spaces of the line before; nil after one with tabs.
        var previous: Int? = 0
        for line in text.utf8.split(
            separator: UInt8(ascii: "\n"), maxSplits: mostLines, omittingEmptySubsequences: false
        ).prefix(mostLines) {
            let lead = line.prefix { $0 == UInt8(ascii: " ") || $0 == UInt8(ascii: "\t") }
            guard lead.endIndex != line.endIndex else {
                continue
            }
            let spaces = lead.filter { $0 == UInt8(ascii: " ") }.count
            if spaces < lead.count {
                tabLines += spaces == 0 ? 1 : 0
                previous = nil
                continue
            }
            spaceLines += spaces > 0 ? 1 : 0
            if let previous, (2...widestStep).contains(spaces - previous) {
                steps[spaces - previous, default: 0] += 1
            }
            previous = spaces
        }
        if tabLines > spaceLines {
            return (true, nil)
        }
        guard let most = steps.max(by: { ($0.value, -$0.key) < ($1.value, -$1.key) }) else {
            return nil
        }
        return (false, most.key)
    }
}
