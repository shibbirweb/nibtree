/// One thing to open at the start.
public enum SessionStep: Equatable, Sendable {
    case workspaceFile(String)
    case folders([String])
}

extension WindowState {
    /// What to open when the app starts without a folder, tried in order until one opens (`sessionSteps`). An empty
    /// session means that the folder was closed on purpose; the last recent folder only stands in for a file from
    /// before there were sessions.
    public var sessionSteps: [SessionStep] {
        var steps: [SessionStep] = []
        if let lastSessionFile, !lastSessionFile.isEmpty {
            steps.append(.workspaceFile(lastSessionFile))
        }
        if !lastSession.isEmpty {
            steps.append(.folders(lastSession))
        } else if !isSessionRecorded, let recent = recentFolders.first, !recent.isEmpty {
            steps.append(.folders([recent]))
        }
        return steps
    }
}
