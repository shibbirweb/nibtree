/// How an editor indents: with tabs or with so many spaces, CodeMirror's `indentUnit` and `tabSize`.
public struct NCodeIndent: Hashable, Sendable {
    public var size: Int
    public var tabSize: Int
    public var usesTabs: Bool

    public init(size: Int = 2, tabSize: Int = 4, usesTabs: Bool = false) {
        self.size = max(1, size)
        self.tabSize = max(1, tabSize)
        self.usesTabs = usesTabs
    }

    /// How many units Backspace takes after nothing but space: up to the step of indentation before it, or a tab. Nil
    /// after anything else.
    package func step(before units: [UInt16]) -> Int? {
        guard let last = units.last, units.allSatisfy({ $0 == 32 || $0 == 9 }) else {
            return nil
        }
        if last == 9 {
            return 1
        }
        let column = columns(units)
        let step = column % size == 0 ? size : column % size
        return units.suffix(step).reversed().prefix { $0 == 32 }.count
    }

    /// How many columns some space takes from the start of a line.
    func columns(_ lead: some Sequence<UInt16>) -> Int {
        lead.reduce(0) { $1 == 9 ? $0 + tabSize - $0 % tabSize : $0 + 1 }
    }

    /// The space before a line that begins at a column.
    func space(_ columns: Int) -> String {
        guard usesTabs else {
            return String(repeating: " ", count: columns)
        }
        return String(repeating: "\t", count: columns / tabSize) + String(repeating: " ", count: columns % tabSize)
    }
}
