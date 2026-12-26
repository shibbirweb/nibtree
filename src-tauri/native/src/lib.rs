//! The Rust core of the native macOS app (native/) behind five C functions, which
//! native/Kit/Sources/CNibtree/include/nibtree.h declares and explains.
//! docs/plans/tasks/nibtree-native/bridge.md has the reasons.

mod bridge;
mod hooks;

use std::ffi::c_void;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::sync::{Mutex, MutexGuard, OnceLock};

use bridge::{Bridge, BridgeCall};
use hooks::Hooks;
pub use hooks::{EventCallback, NibtreeBytes, NibtreeHooks, ReplyCallback, StreamCallback};

static BRIDGE: OnceLock<Bridge> = OnceLock::new();

/// Ids of the calls made before the start: there was no callback to answer them with.
static EARLY_CALLS: Mutex<Vec<u64>> = Mutex::new(Vec::new());

fn early_calls() -> MutexGuard<'static, Vec<u64>> {
    EARLY_CALLS.lock().unwrap_or_else(|poisoned| poisoned.into_inner())
}

/// The program's arguments after its name. Not `std::env::args`, which panics on one that is not UTF-8.
fn program_args() -> Vec<String> {
    std::env::args_os().skip(1).map(|arg| arg.to_string_lossy().into_owned()).collect()
}

/// No panic crosses to Swift (the release build aborts instead, as the desktop app does).
fn guarded<T>(fallback: T, work: impl FnOnce() -> T) -> T {
    catch_unwind(AssertUnwindSafe(work)).unwrap_or(fallback)
}

#[no_mangle]
pub extern "C" fn nibtree_prepare() -> i32 {
    guarded(1, || nibtree_lib::native::prepare(&program_args()).unwrap_or(-1))
}

#[no_mangle]
pub extern "C" fn nibtree_start(hooks: NibtreeHooks, context: *mut c_void) -> bool {
    guarded(false, || {
        // Held to the end, so two starts at once make one core.
        let mut early = early_calls();
        if BRIDGE.get().is_some() {
            return false;
        }
        let Some(hooks) = Hooks::new(hooks, context) else {
            return false;
        };
        let Ok(bridge) = Bridge::start(&program_args(), hooks) else {
            return false;
        };
        let bridge = BRIDGE.get_or_init(|| bridge);
        early.drain(..).for_each(|call_id| bridge.refuse_early(call_id));
        true
    })
}

/// # Safety
/// Each of the bytes is null, or points to `length` readable bytes.
#[no_mangle]
pub unsafe extern "C" fn nibtree_call(
    call_id: u64,
    window: NibtreeBytes,
    command: NibtreeBytes,
    args: NibtreeBytes,
    raw: NibtreeBytes,
) {
    guarded((), || {
        // Safety: the caller's promise, passed on.
        let [window, command, args, raw] = [window, command, args, raw].map(|bytes| unsafe { bytes.to_vec() });
        let call = BridgeCall { call_id, window, command, args, raw };
        if let Some(bridge) = BRIDGE.get() {
            return bridge.call(call);
        }
        let mut early = early_calls();
        // It may have started while this call waited for the lock.
        match BRIDGE.get() {
            Some(bridge) => bridge.call(call),
            None => early.push(call.call_id),
        }
    })
}

/// # Safety
/// The bytes are null, or point to `length` readable bytes.
#[no_mangle]
pub unsafe extern "C" fn nibtree_release_window(window: NibtreeBytes) {
    guarded((), || {
        // Safety: the caller's promise, passed on.
        let window = unsafe { window.to_vec() };
        if let (Some(bridge), Ok(window_label)) = (BRIDGE.get(), std::str::from_utf8(&window)) {
            bridge.release_window(window_label);
        }
    })
}

#[no_mangle]
pub extern "C" fn nibtree_shutdown() -> i32 {
    guarded(1, || BRIDGE.get().map(Bridge::shutdown).unwrap_or_default())
}

#[cfg(test)]
mod tests;
