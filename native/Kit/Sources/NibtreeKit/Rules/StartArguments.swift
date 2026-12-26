/// What the program was started with.
public enum StartArguments {
    /// The folder to open: the first argument that is not an option. `arguments` begins with the program's own path.
    public static func folderPath(_ arguments: [String], workingFolder: String) -> String? {
        arguments.dropFirst().first { !$0.isEmpty && !$0.hasPrefix("-") }
            .map { FilePath.absolute($0, in: workingFolder) }
    }
}
