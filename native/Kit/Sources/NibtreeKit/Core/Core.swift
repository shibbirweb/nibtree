import CNibtree

/// The Rust core, behind the C interface of `nibtree.h`.
public enum Core {
    /// First thing in `main`. An exit code when git started this program to ask for a password, or when it ran as the
    /// command line tool: the program then ends with it. Nil when the app goes on.
    public static func prepare() -> Int32? {
        let exitCode = nibtree_prepare()
        return exitCode < 0 ? nil : exitCode
    }
}
