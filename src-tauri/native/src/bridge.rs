//! Runs commands for Swift on a tokio runtime of its own and sends their answers through the hooks.

use std::future::poll_fn;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::sync::Arc;
use std::task::{Context, Poll};

use nibtree_lib::browser::{AppError, AppResult, Channels, Events, Reply, Runtime};
use nibtree_lib::native;
use serde_json::{Map, Value};
use tokio::sync::mpsc::{unbounded_channel, UnboundedReceiver, UnboundedSender};

use crate::hooks::Hooks;

/// A call as it came from Swift. It is read on the core's threads, so the caller only pays for the copy.
#[derive(Default)]
pub struct BridgeCall {
    pub call_id: u64,
    pub window: Vec<u8>,
    pub command: Vec<u8>,
    pub args: Vec<u8>,
    pub raw: Vec<u8>,
}

pub struct Bridge {
    runtime: Arc<Runtime>,
    hooks: Arc<Hooks>,
    calls: UnboundedSender<BridgeCall>,
    /// Runs the calls for as long as the bridge lives.
    executor: tokio::runtime::Runtime,
}

impl Bridge {
    /// `args` are the program's arguments after its name.
    pub fn start(args: &[String], hooks: Hooks) -> std::io::Result<Bridge> {
        let executor = tokio::runtime::Builder::new_multi_thread().thread_name("nibtree-core").enable_all().build()?;
        let hooks = Arc::new(hooks);
        let event_hooks = hooks.clone();
        let events: Events = Arc::new(move |target, event, payload| event_hooks.event(target, event, &payload));
        let runtime = Arc::new(native::start(args, events));
        let (calls, queued) = unbounded_channel();
        executor.spawn(run_calls(runtime.clone(), hooks.clone(), queued));
        Ok(Bridge { runtime, hooks, calls, executor })
    }

    pub fn call(&self, call: BridgeCall) {
        let _ = self.calls.send(call);
    }

    /// Answers a call that was made before the start.
    pub fn refuse_early(&self, call_id: u64) {
        let hooks = self.hooks.clone();
        self.executor.spawn(async move {
            hooks.reply(call_id, Err(AppError::invalid("The call came before nibtree_start")));
        });
    }

    pub fn release_window(&self, window_label: &str) {
        self.runtime.release_tab(window_label);
    }

    /// Returns the program's exit code. Commands that already run still answer.
    pub fn shutdown(&self) -> i32 {
        self.hooks.close();
        native::shutdown(&self.runtime)
    }
}

/// Starts the calls one after the other. A short command (a key sent to a terminal) ends within its first poll, so
/// those keep their order; one that waits goes on in a task of its own.
async fn run_calls(runtime: Arc<Runtime>, hooks: Arc<Hooks>, mut queued: UnboundedReceiver<BridgeCall>) {
    let stream_hooks = hooks.clone();
    let channels: Channels = Arc::new(move |channel_id, body| stream_hooks.stream(channel_id, body));
    while let Some(call) = queued.recv().await {
        let call_id = call.call_id;
        if hooks.is_closed() {
            hooks.reply(call_id, Err(AppError::invalid("Nibtree is closing")));
            continue;
        }
        let mut reply = match begin(&runtime, channels.clone(), call) {
            Ok(reply) => reply,
            Err(error) => {
                hooks.reply(call_id, Err(error));
                continue;
            }
        };
        let first = poll_fn(|context| Poll::Ready(poll_reply(&mut reply, context))).await;
        if let Poll::Ready(result) = first {
            hooks.reply(call_id, result);
            continue;
        }
        let hooks = hooks.clone();
        tokio::spawn(async move {
            let result = poll_fn(|context| poll_reply(&mut reply, context)).await;
            hooks.reply(call_id, result);
        });
    }
}

fn begin(runtime: &Runtime, channels: Channels, call: BridgeCall) -> AppResult<Reply> {
    let window_label = text(call.window, "window")?;
    let command_name = text(call.command, "command")?;
    let args: Map<String, Value> = if call.args.is_empty() {
        Map::new()
    } else {
        serde_json::from_slice(&call.args)
            .map_err(|err| AppError::invalid(format!("The arguments are not a JSON object: {err}")))?
    };
    if native::windows::is_window_call(&command_name) {
        return Ok(native::windows::call(runtime, &command_name, args, &window_label));
    }
    if native::mcp::is_picture_call(&command_name) {
        return Ok(native::mcp::answer_picture(runtime, args, call.raw));
    }
    let raw = (!call.raw.is_empty()).then_some(call.raw);
    Ok(runtime.call(&command_name, args, &window_label, raw, channels))
}

fn text(bytes: Vec<u8>, what: &str) -> AppResult<String> {
    String::from_utf8(bytes).map_err(|_| AppError::invalid(format!("The {what} is not UTF-8")))
}

/// A command that panics answers with an error (the release build ends the app instead, as the desktop app does).
pub(crate) fn poll_reply(reply: &mut Reply, context: &mut Context<'_>) -> Poll<AppResult<Value>> {
    catch_unwind(AssertUnwindSafe(|| reply.as_mut().poll(context)))
        .unwrap_or_else(|_| Poll::Ready(Err(AppError::invalid("The command stopped unexpectedly"))))
}
