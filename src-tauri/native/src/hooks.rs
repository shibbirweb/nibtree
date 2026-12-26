//! What crosses to Swift: bytes and the three callbacks, as
//! native/Kit/Sources/CNibtree/include/nibtree.h declares them.

use std::ffi::c_void;
use std::sync::atomic::{AtomicBool, Ordering};

use nibtree_lib::browser::{AppError, AppResult, ChannelBody, Target};
use serde_json::Value;

pub const TARGET_ALL: u32 = 0;
pub const TARGET_WINDOW: u32 = 1;
pub const TARGET_ALL_BUT: u32 = 2;

/// Bytes owned by the side that passes them, valid during the call. Null with length 0 is empty.
#[repr(C)]
#[derive(Clone, Copy)]
pub struct NibtreeBytes {
    pub data: *const u8,
    pub length: usize,
}

impl NibtreeBytes {
    pub fn of(bytes: &[u8]) -> NibtreeBytes {
        NibtreeBytes { data: bytes.as_ptr(), length: bytes.len() }
    }

    /// # Safety
    /// `data` is null, or points to `length` readable bytes.
    pub unsafe fn to_vec(self) -> Vec<u8> {
        if self.data.is_null() || self.length == 0 {
            return Vec::new();
        }
        // Safety: not null, and the caller promises `length` readable bytes.
        unsafe { std::slice::from_raw_parts(self.data, self.length) }.to_vec()
    }
}

pub type ReplyCallback = extern "C" fn(context: *mut c_void, call_id: u64, ok: bool, json: NibtreeBytes);
pub type EventCallback = extern "C" fn(
    context: *mut c_void,
    target: u32,
    window: NibtreeBytes,
    name: NibtreeBytes,
    json: NibtreeBytes,
);
pub type StreamCallback = extern "C" fn(context: *mut c_void, channel_id: u32, raw: bool, bytes: NibtreeBytes);

/// The callbacks as C passes them: any of them may be null.
#[repr(C)]
#[derive(Clone, Copy)]
pub struct NibtreeHooks {
    pub reply: Option<ReplyCallback>,
    pub event: Option<EventCallback>,
    pub stream: Option<StreamCallback>,
}

/// Swift's pointer, only handed back to its callbacks.
struct Context(*mut c_void);

// Safety: Rust never reads through it, and the header asks Swift for callbacks that may run on any thread.
unsafe impl Send for Context {}
// Safety: as above.
unsafe impl Sync for Context {}

/// The way to Swift.
pub struct Hooks {
    reply: ReplyCallback,
    event: EventCallback,
    stream: StreamCallback,
    context: Context,
    closed: AtomicBool,
}

impl Hooks {
    /// None when a callback is missing.
    pub fn new(hooks: NibtreeHooks, context: *mut c_void) -> Option<Hooks> {
        Some(Hooks {
            reply: hooks.reply?,
            event: hooks.event?,
            stream: hooks.stream?,
            context: Context(context),
            closed: AtomicBool::new(false),
        })
    }

    /// The app is ending: only replies still go out.
    pub fn close(&self) {
        self.closed.store(true, Ordering::SeqCst);
    }

    pub fn is_closed(&self) -> bool {
        self.closed.load(Ordering::SeqCst)
    }

    pub fn reply(&self, call_id: u64, result: AppResult<Value>) {
        let (ok, json) = match result {
            Ok(value) => (true, serde_json::to_vec(&value)),
            Err(error) => (false, serde_json::to_vec(&error)),
        };
        let json = json.unwrap_or_else(|_| b"null".to_vec());
        (self.reply)(self.context.0, call_id, ok, NibtreeBytes::of(&json));
    }

    pub fn event(&self, target: Target<'_>, name: &str, payload: &Value) {
        if self.is_closed() {
            return;
        }
        let (kind, window) = match target {
            Target::All => (TARGET_ALL, ""),
            Target::Window(window_label) => (TARGET_WINDOW, window_label),
            Target::AllBut(window_label) => (TARGET_ALL_BUT, window_label),
        };
        let json = payload.to_string();
        let [window, name, json] = [window, name, json.as_str()].map(|text| NibtreeBytes::of(text.as_bytes()));
        (self.event)(self.context.0, kind, window, name, json);
    }

    /// An error once the app is ending, so what writes to the stream stops.
    pub fn stream(&self, channel_id: u32, body: ChannelBody) -> AppResult<()> {
        if self.is_closed() {
            return Err(AppError::invalid("Nibtree is closing"));
        }
        let (raw, bytes) = match body {
            ChannelBody::Json(json) => (false, json.into_bytes()),
            ChannelBody::Raw(bytes) => (true, bytes),
        };
        (self.stream)(self.context.0, channel_id, raw, NibtreeBytes::of(&bytes));
        Ok(())
    }
}
