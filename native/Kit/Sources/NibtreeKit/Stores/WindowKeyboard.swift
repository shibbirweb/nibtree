/// Who may take the keyboard of a window. Files open a while after someone asked for them, and by then a person may type
/// elsewhere: whatever gives an editor the keyboard later claims it first, and asks here when the time has come.
@MainActor
public final class WindowKeyboard {
    /// Who had the keyboard when it was claimed.
    struct Claim {
        fileprivate weak var holder: AnyObject?
    }

    /// A popup, a dialog or a menu lies over the window.
    public var isCovered: () -> Bool = { false }
    /// The view with the keyboard; nil when none has it.
    public var holder: () -> AnyObject? = { nil }

    public init() {}

    func claim() -> Claim {
        Claim(holder: holder())
    }

    /// Not under something that lies over the window, and not when the keyboard went elsewhere meanwhile. The view that
    /// had it may be gone: then nobody has it.
    func allows(_ claim: Claim) -> Bool {
        guard !isCovered() else {
            return false
        }
        guard let now = holder() else {
            return true
        }
        return now === claim.holder
    }
}
