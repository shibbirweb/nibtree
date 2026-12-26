/// Saves of one file follow each other (`src/lib/views/files/saveQueue.ts`): one asked for while another still writes
/// waits for it, then writes the newest text.
@MainActor
enum SaveQueue {
    /// Returns once `isBusy` says no; false when it still says yes after `limit`.
    static func whenIdle(
        step: Duration = .milliseconds(50), limit: Duration = .seconds(10), _ isBusy: () -> Bool
    ) async -> Bool {
        var waited = Duration.zero
        while isBusy() {
            if waited >= limit {
                return false
            }
            // Someone who gave up must not make this turn round without a pause.
            guard (try? await Task.sleep(for: step)) != nil else {
                return !isBusy()
            }
            waited += step
        }
        return true
    }
}
