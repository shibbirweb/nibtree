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
}
