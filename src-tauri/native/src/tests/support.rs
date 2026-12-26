//! A bridge as Swift uses it: callbacks that copy what they get, and helpers that wait for it.

use std::ffi::c_void;
use std::path::PathBuf;
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Condvar, Mutex, MutexGuard, OnceLock};
use std::time::{Duration, Instant};

use serde_json::Value;

use crate::bridge::{Bridge, BridgeCall};
use crate::hooks::{Hooks, NibtreeBytes, NibtreeHooks};

const PATIENCE: Duration = Duration::from_secs(60);

/// A home folder of its own for this test run, set before anything reads the environment.
pub fn sandbox_home() -> &'static PathBuf {
    static HOME: OnceLock<PathBuf> = OnceLock::new();
    HOME.get_or_init(|| {
        let home = std::env::temp_dir().join(format!("nibtree-native-home-{}", std::process::id()));
        std::fs::create_dir_all(&home).expect("create the home folder");
        let global_config = home.join("gitconfig");
        std::fs::write(&global_config, "").expect("write an empty git config");
        // Without one, zsh asks a new user questions instead of running what the test types.
        std::fs::write(home.join(".zshrc"), "").expect("write an empty zshrc");
        std::env::set_var("HOME", &home);
        std::env::set_var("USERPROFILE", &home);
        std::env::set_var("GIT_CONFIG_NOSYSTEM", "1");
        std::env::set_var("GIT_CONFIG_GLOBAL", &global_config);
        home
    })
}

/// For a test that writes state.json: all tests share the file, so they take turns.
pub fn state_file() -> MutexGuard<'static, ()> {
    static TURN: Mutex<()> = Mutex::new(());
    TURN.lock().unwrap_or_else(|poisoned| poisoned.into_inner())
}

#[derive(Debug, Clone)]
pub enum Seen {
    Reply { call_id: u64, ok: bool, json: Value },
    Event { target: u32, window: String, name: String, payload: Value },
    Stream { channel_id: u32, raw: bool, bytes: Vec<u8> },
}

/// Everything the callbacks got, in order.
#[derive(Default)]
pub struct Recorder {
    seen: Mutex<Vec<Seen>>,
    changed: Condvar,
}

impl Recorder {
    fn add(&self, seen: Seen) {
        self.seen.lock().unwrap().push(seen);
        self.changed.notify_all();
    }

    pub fn all(&self) -> Vec<Seen> {
        self.seen.lock().unwrap().clone()
    }

    /// Waits until `find` finds something in what arrived so far.
    pub fn wait_for<T>(&self, what: &str, find: impl Fn(&[Seen]) -> Option<T>) -> T {
        self.wait_at_most(PATIENCE, find).unwrap_or_else(|| panic!("{what} did not arrive"))
    }

    pub fn wait_at_most<T>(&self, patience: Duration, find: impl Fn(&[Seen]) -> Option<T>) -> Option<T> {
        let deadline = Instant::now() + patience;
        let mut seen = self.seen.lock().unwrap();
        loop {
            if let Some(found) = find(&seen) {
                return Some(found);
            }
            let left = deadline.checked_duration_since(Instant::now())?;
            seen = self.changed.wait_timeout(seen, left).unwrap().0;
        }
    }

    pub fn answer(&self, call_id: u64) -> Result<Value, Value> {
        self.wait_for(&format!("the reply to call {call_id}"), |seen| {
            seen.iter().find_map(|item| match item {
                Seen::Reply { call_id: id, ok, json } if *id == call_id => {
                    Some(if *ok { Ok(json.clone()) } else { Err(json.clone()) })
                }
                _ => None,
            })
        })
    }
}

fn copied(bytes: NibtreeBytes) -> Vec<u8> {
    // Safety: the bridge passes valid bytes during the callback.
    unsafe { bytes.to_vec() }
}

fn recorder(context: *mut c_void) -> &'static Recorder {
    // Safety: `hooks` leaked the recorder this points to.
    unsafe { &*context.cast::<Recorder>() }
}

fn json(bytes: NibtreeBytes) -> Value {
    serde_json::from_slice(&copied(bytes)).expect("valid JSON")
}

fn text(bytes: NibtreeBytes) -> String {
    String::from_utf8(copied(bytes)).expect("valid UTF-8")
}

extern "C" fn on_reply(context: *mut c_void, call_id: u64, ok: bool, body: NibtreeBytes) {
    recorder(context).add(Seen::Reply { call_id, ok, json: json(body) });
}

extern "C" fn on_event(
    context: *mut c_void,
    target: u32,
    window: NibtreeBytes,
    name: NibtreeBytes,
    payload: NibtreeBytes,
) {
    let seen = Seen::Event { target, window: text(window), name: text(name), payload: json(payload) };
    recorder(context).add(seen);
}

extern "C" fn on_stream(context: *mut c_void, channel_id: u32, raw: bool, bytes: NibtreeBytes) {
    recorder(context).add(Seen::Stream { channel_id, raw, bytes: copied(bytes) });
}

/// The callbacks and their context, a recorder that lives as long as the tests.
pub fn hooks() -> (NibtreeHooks, *mut c_void, &'static Recorder) {
    let recorder: &'static Recorder = Box::leak(Box::<Recorder>::default());
    let context = std::ptr::from_ref(recorder).cast_mut().cast::<c_void>();
    let hooks = NibtreeHooks { reply: Some(on_reply), event: Some(on_event), stream: Some(on_stream) };
    (hooks, context, recorder)
}

/// One bridge of its own, with a window called `main`.
pub struct Client {
    pub bridge: Bridge,
    pub recorder: &'static Recorder,
    next_id: AtomicU64,
}

impl Client {
    pub fn start() -> Client {
        Client::start_with(&[])
    }

    pub fn start_with(args: &[&str]) -> Client {
        sandbox_home();
        let (hooks, context, recorder) = hooks();
        let args: Vec<String> = args.iter().map(|arg| arg.to_string()).collect();
        let hooks = Hooks::new(hooks, context).expect("every callback");
        let bridge = Bridge::start(&args, hooks).expect("a bridge");
        Client { bridge, recorder, next_id: AtomicU64::new(1) }
    }

    /// Sends a call and returns its id without waiting.
    pub fn send(&self, call: BridgeCall) -> u64 {
        let call_id = self.next_id.fetch_add(1, Ordering::Relaxed);
        self.bridge.call(BridgeCall { call_id, ..call });
        call_id
    }

    pub fn send_in(&self, window_label: &str, command_name: &str, args: Value) -> u64 {
        self.send(BridgeCall {
            window: window_label.into(),
            command: command_name.into(),
            args: args.to_string().into_bytes(),
            ..BridgeCall::default()
        })
    }

    pub fn call(&self, command_name: &str, args: Value) -> Result<Value, Value> {
        self.recorder.answer(self.send_in("main", command_name, args))
    }
}
