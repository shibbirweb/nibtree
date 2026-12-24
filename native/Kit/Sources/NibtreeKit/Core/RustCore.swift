import CNibtree
import Foundation

/// The real core, over the C interface of `nibtree.h`. There is one for the process, because it starts only once.
public final class RustCore: CoreTransport {
    public static let shared = RustCore()

    private init() {}

    public func start(_ receiver: any CoreReceiver) -> Bool {
        // The core keeps the pointer until the process ends, so a started one is never released.
        let context = Unmanaged.passRetained(Context(receiver))
        let hooks = nibtree_hooks(
            reply: { context, callId, succeeded, json in
                Context.receiver(context)?.receiveReply(callId: callId, succeeded: succeeded, json: Data(copying: json))
            },
            event: { context, target, window, name, json in
                guard let target = CoreTarget(target, window: window) else {
                    return
                }
                let event = CoreEvent(name: String(copying: name), json: Data(copying: json))
                Context.receiver(context)?.receiveEvent(event, for: target)
            },
            stream: { context, channelId, isRaw, bytes in
                let data = Data(copying: bytes)
                Context.receiver(context)?.receiveMessage(isRaw ? .raw(data) : .json(data), channelId: channelId)
            })
        guard nibtree_start(hooks, context.toOpaque()) else {
            context.release()
            return false
        }
        return true
    }

    public func call(_ call: CoreCall) {
        Data(call.windowLabel.utf8).withCoreBytes { window in
            Data(call.command.utf8).withCoreBytes { command in
                call.arguments.withCoreBytes { arguments in
                    call.raw.withCoreBytes { raw in
                        nibtree_call(call.callId, window, command, arguments, raw)
                    }
                }
            }
        }
    }

    public func releaseWindow(_ windowLabel: String) {
        Data(windowLabel.utf8).withCoreBytes { window in
            nibtree_release_window(window)
        }
    }

    public func shutdown() -> Int32 {
        nibtree_shutdown()
    }

    /// What the core hands back in each callback.
    private final class Context: Sendable {
        private let receiver: any CoreReceiver

        init(_ receiver: any CoreReceiver) {
            self.receiver = receiver
        }

        static func receiver(_ context: UnsafeMutableRawPointer?) -> (any CoreReceiver)? {
            guard let context else {
                return nil
            }
            return Unmanaged<Context>.fromOpaque(context).takeUnretainedValue().receiver
        }
    }
}

extension CoreTarget {
    /// Nil for a target this app does not know.
    fileprivate init?(_ target: UInt32, window: nibtree_bytes) {
        switch target {
        case UInt32(NIBTREE_TARGET_ALL): self = .all
        case UInt32(NIBTREE_TARGET_WINDOW): self = .window(String(copying: window))
        case UInt32(NIBTREE_TARGET_ALL_BUT): self = .allBut(String(copying: window))
        default: return nil
        }
    }
}

extension Data {
    /// The core's bytes are valid only during the callback.
    fileprivate init(copying bytes: nibtree_bytes) {
        guard let start = bytes.data, bytes.length > 0 else {
            self.init()
            return
        }
        self.init(bytes: start, count: bytes.length)
    }

    fileprivate func withCoreBytes(_ body: (nibtree_bytes) -> Void) {
        withUnsafeBytes { (buffer: UnsafeRawBufferPointer) in
            let bytes = buffer.bindMemory(to: UInt8.self)
            body(nibtree_bytes(data: bytes.baseAddress, length: bytes.count))
        }
    }
}

extension String {
    fileprivate init(copying bytes: nibtree_bytes) {
        self.init(decoding: Data(copying: bytes), as: UTF8.self)
    }
}
