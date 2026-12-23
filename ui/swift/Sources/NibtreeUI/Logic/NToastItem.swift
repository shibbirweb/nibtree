/// A toast's link and what it does: the Swift side of ui/web `logic/toastModel.ts` `ToastAction`.
public struct NToastAction: Sendable {
    public let label: String
    public let run: @MainActor @Sendable () -> Void

    public init(label: String, run: @escaping @MainActor @Sendable () -> Void) {
        self.label = label
        self.run = run
    }
}

/// One toast of an `NToastHost`: the Swift side of ui/web `logic/toastModel.ts` `ToastItem`. The kinds' icons, colors
/// and names are `NNotificationKind`'s.
public struct NToastItem: Identifiable, Sendable {
    public typealias Kind = NNotificationKind

    public let id: Int
    public let kind: Kind
    public let title: String
    public let detail: String?
    public let action: NToastAction?
    /// Where it came from, such as the repository a push ran in.
    public let source: String?

    public init(
        id: Int, kind: Kind, title: String, detail: String? = nil, action: NToastAction? = nil, source: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.detail = detail
        self.action = action
        self.source = source
    }

    /// toastModel.ts's `toastTimeout`: how long a toast stays. Errors stay longest, so there is time to read them; a
    /// toast with a link stays a little longer than a plain one.
    public static func timeout(_ kind: Kind, hasAction: Bool = false) -> Duration {
        switch kind {
        case .error: .milliseconds(9000)
        case .warning: .milliseconds(6000)
        case .info, .success: .milliseconds(hasAction ? 8000 : 3500)
        }
    }
}
