import Foundation

/// A value several threads read and change, one at a time. (`Mutex` needs macOS 15.) Never call into Rust, resume a
/// continuation or finish a stream inside `withValue`: they may come back here and wait for the same lock.
final class LockedBox<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Value

    init(_ value: Value) {
        self.value = value
    }

    func withValue<Result>(_ body: (inout Value) throws -> Result) rethrows -> Result {
        lock.lock()
        defer { lock.unlock() }
        return try body(&value)
    }
}
