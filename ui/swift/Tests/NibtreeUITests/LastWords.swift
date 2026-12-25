import Darwin

/// Prints where the tests are when their process ends by a signal or by `exit` in the middle of a window test, which
/// otherwise leaves nothing in the log.
enum LastWords {
    @MainActor private static var isListening = false

    @MainActor
    static func listen() {
        guard !isListening else {
            return
        }
        isListening = true
        // A stack that ran over has no room left for the handler.
        var stack = stack_t(ss_sp: malloc(1 << 18), ss_size: 1 << 18, ss_flags: 0)
        sigaltstack(&stack, nil)
        for signal in [SIGSEGV, SIGBUS, SIGILL, SIGTRAP, SIGABRT, SIGTERM] {
            var action = sigaction()
            action.__sigaction_u.__sa_handler = { code in
                LastWords.say()
                _exit(128 + code)
            }
            action.sa_flags = SA_ONSTACK
            sigaction(signal, &action, nil)
        }
        atexit { LastWords.say() }
    }

    static func say() {
        var frames = [UnsafeMutableRawPointer?](repeating: nil, count: 120)
        let count = backtrace(&frames, Int32(frames.count))
        backtrace_symbols_fd(&frames, count, STDERR_FILENO)
    }
}
