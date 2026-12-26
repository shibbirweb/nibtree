//! What the MCP server (mcp/) needs from the native macOS app: its events, whether it has a window, and pictures of
//! its windows. Swift draws a picture from the window's own views, so macOS asks for no permission: the host sends the
//! event `mcp-picture-request` to one window, and that one answers with the call `native_mcp_picture`.

use std::collections::HashMap;
use std::sync::atomic::Ordering;
use std::sync::{mpsc, Mutex, MutexGuard};
use std::time::Duration;

use serde::Deserialize;
use serde_json::{json, Map, Value};

use crate::browser::Runtime;
use crate::error::{AppError, AppResult};
use crate::host::{HostApp, Reply};
use crate::mcp::Host;

/// Asks a window for its picture: `{ requestId }`.
pub const PICTURE_EVENT: &str = "mcp-picture-request";
/// The answer: the arguments `requestId` and `error`, and the PNG as raw bytes when there is no error.
const PICTURE_CALL: &str = "native_mcp_picture";
const PICTURE_TIMEOUT: Duration = Duration::from_secs(10);

const NOT_READY: &str = "The app window is not ready";
const NO_ANSWER: &str = "The app did not draw its window in time";
const CLOSING: &str = "Nibtree is closing";
const NO_IMAGE: &str = "The app window gave no picture";

type Picture = Result<Vec<u8>, String>;

#[derive(Default)]
struct Waiting {
    last_id: u64,
    is_closed: bool,
    requests: HashMap<u64, mpsc::Sender<Picture>>,
}

/// The pictures that were asked for and have no answer yet (mcp/bridge.rs does the same for UI tools).
#[derive(Default)]
pub struct Pictures {
    waiting: Mutex<Waiting>,
}

impl Pictures {
    fn waiting(&self) -> MutexGuard<'_, Waiting> {
        self.waiting.lock().unwrap_or_else(|poisoned| poisoned.into_inner())
    }

    /// Asks with `send` and waits for the answer, on the thread of the caller: never one of tokio's.
    fn ask(&self, timeout: Duration, send: impl FnOnce(u64)) -> Picture {
        let (sender, receiver) = mpsc::channel();
        let request_id = {
            let mut waiting = self.waiting();
            if waiting.is_closed {
                return Err(CLOSING.to_string());
            }
            waiting.last_id += 1;
            let request_id = waiting.last_id;
            waiting.requests.insert(request_id, sender);
            request_id
        };
        send(request_id);
        let answer = receiver.recv_timeout(timeout);
        self.waiting().requests.remove(&request_id);
        match answer {
            Ok(picture) => picture,
            Err(mpsc::RecvTimeoutError::Timeout) => Err(NO_ANSWER.to_string()),
            Err(mpsc::RecvTimeoutError::Disconnected) => Err(CLOSING.to_string()),
        }
    }

    /// An answer that comes too late, or for a request nobody made, does nothing.
    fn answer(&self, request_id: u64, picture: Picture) {
        let sender = self.waiting().requests.remove(&request_id);
        if let Some(sender) = sender {
            let _ = sender.send(picture);
        }
    }

    /// The app ends: whoever waits goes on, and nobody waits after this.
    pub fn close(&self) {
        let requests = {
            let mut waiting = self.waiting();
            waiting.is_closed = true;
            std::mem::take(&mut waiting.requests)
        };
        drop(requests);
    }
}

pub struct NativeHost {
    app: HostApp,
}

impl NativeHost {
    pub fn new(app: HostApp) -> NativeHost {
        NativeHost { app }
    }

    /// The window that was asked for, else the one focused last, else the first.
    fn picture_window(&self, window_label: Option<&str>) -> Option<String> {
        let book = self.app.state().window_book();
        window_label.filter(|label| book.contains(label)).map(str::to_string).or_else(|| book.focused())
    }

    fn picture(&self, window_label: Option<&str>) -> Picture {
        if !self.window_ready() {
            return Err(NOT_READY.to_string());
        }
        let window_label = self.picture_window(window_label).ok_or(NOT_READY)?;
        self.app.state().native_pictures.ask(PICTURE_TIMEOUT, |request_id| {
            self.emit_to(&window_label, PICTURE_EVENT, json!({ "requestId": request_id }));
        })
    }
}

impl Host for NativeHost {
    fn emit(&self, event: &str, payload: Value) {
        let _ = self.app.emit(event, payload);
    }

    fn emit_to(&self, window_label: &str, event: &str, payload: Value) {
        let _ = self.app.emit_to(window_label, event, payload);
    }

    fn window_ready(&self) -> bool {
        let state = self.app.state();
        !state.quitting.load(Ordering::SeqCst) && state.window_book().focused().is_some()
    }

    fn screenshot_png(&self) -> Result<Vec<u8>, String> {
        self.picture(None)
    }

    fn screenshot_window_png(&self, window_label: &str) -> Result<Vec<u8>, String> {
        self.picture(Some(window_label))
    }
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct PictureArgs {
    request_id: u64,
    error: Option<String>,
}

pub fn is_picture_call(command_name: &str) -> bool {
    command_name == PICTURE_CALL
}

/// `native_mcp_picture`: a window's answer, with the PNG in `raw`.
pub fn answer_picture(runtime: &Runtime, args: Map<String, Value>, raw: Vec<u8>) -> Reply {
    let result = take_answer(runtime, args, raw).map(|()| Value::Null);
    Box::pin(async move { result })
}

fn take_answer(runtime: &Runtime, args: Map<String, Value>, raw: Vec<u8>) -> AppResult<()> {
    let args: PictureArgs = serde_json::from_value(Value::Object(args))
        .map_err(|err| AppError::invalid(format!("The arguments of {PICTURE_CALL}: {err}")))?;
    let picture = match args.error {
        Some(message) => Err(message),
        None if raw.is_empty() => Err(NO_IMAGE.to_string()),
        None => Ok(raw),
    };
    runtime.state().native_pictures.answer(args.request_id, picture);
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::Arc;

    const LONG: Duration = Duration::from_secs(60);

    #[test]
    fn a_late_answer_is_dropped_and_an_unknown_one_does_nothing() {
        let pictures = Pictures::default();
        let mut asked = 0;
        assert_eq!(pictures.ask(Duration::from_millis(1), |request_id| asked = request_id), Err(NO_ANSWER.to_string()));
        pictures.answer(asked, Ok(vec![1]));
        pictures.answer(99, Ok(vec![1]));
        assert!(pictures.waiting().requests.is_empty());
        let next = pictures.ask(LONG, |request_id| {
            assert_ne!(request_id, asked);
            pictures.answer(asked, Ok(vec![1]));
            pictures.answer(request_id, Ok(vec![2]));
        });
        assert_eq!(next, Ok(vec![2]), "never the answer to an older request");
    }

    #[test]
    fn closing_wakes_who_waits_and_refuses_the_next() {
        let pictures = Arc::new(Pictures::default());
        let (asked, was_asked) = mpsc::channel();
        let waiting = {
            let pictures = pictures.clone();
            std::thread::spawn(move || pictures.ask(LONG, |request_id| asked.send(request_id).unwrap()))
        };
        was_asked.recv().unwrap();
        pictures.close();
        assert_eq!(waiting.join().unwrap(), Err(CLOSING.to_string()));
        assert_eq!(pictures.ask(LONG, |_| panic!("nobody is asked anymore")), Err(CLOSING.to_string()));
    }
}
