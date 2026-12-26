/// The color of a project: its glow at the left of the header, and its tile on the welcome screen (`badgeColor` in
/// `src/lib/views/welcomeModel.ts`).
public enum ProjectColor: String, CaseIterable, Sendable {
    case blue, green, magenta, cyan, red

    /// The same for a project each time and in both apps. `projectId` is what `OpenWorkspace.id` says.
    public static func of(_ projectId: String) -> ProjectColor {
        // The current app's whole numbers of 32 bits, over the characters as Unicode counts them.
        let hash = projectId.unicodeScalars.reduce(UInt32(0)) { $0 &* 31 &+ $1.value }
        return allCases[Int(hash % UInt32(allCases.count))]
    }

    /// The header's color; nil for none (`src/lib/stores/projectTint.ts`).
    public static func ofHeader(isOn: Bool, workspaceId: String?) -> ProjectColor? {
        isOn ? workspaceId.flatMap { $0.isEmpty ? nil : of($0) } : nil
    }
}
