use std::collections::HashMap;
use std::task::{Context, Poll, Waker};

use nibtree_lib::browser::{AppResult, Reply};
use serde_json::{json, Value};

use crate::bridge::{poll_reply, BridgeCall};
use crate::hooks::{NibtreeBytes, NibtreeHooks, TARGET_ALL, TARGET_ALL_BUT};

mod header;
mod mcp;
mod streams;
mod support;
mod windows;

use support::{hooks, sandbox_home, state_file, Client, Seen};

fn assert_invalid(error: &Value, part: &str) {
    assert_eq!(error["kind"], "invalid", "{error}");
    assert!(error["message"].as_str().unwrap().contains(part), "{error}");
}

#[test]
fn a_call_answers_with_its_id() {
    let client = Client::start();
    let first = client.send_in("one", "window_startup", json!({}));
    let second = client.send_in("two", "window_startup", json!({}));
    assert_eq!(client.recorder.answer(second).unwrap()["label"], "two");
    assert_eq!(client.recorder.answer(first).unwrap()["label"], "one");
}

#[test]
fn calls_from_several_threads_each_get_one_answer() {
    const THREADS: usize = 8;
    const CALLS: usize = 50;
    let client = Client::start();
    std::thread::scope(|scope| {
        for thread in 0..THREADS {
            let client = &client;
            scope.spawn(move || {
                for number in 0..CALLS {
                    let window_label = format!("window-{thread}-{number}");
                    let call_id = client.send_in(&window_label, "window_startup", json!({}));
                    assert_eq!(client.recorder.answer(call_id).unwrap()["label"], window_label);
                }
            });
        }
    });
    let mut answers: HashMap<u64, usize> = HashMap::new();
    for seen in client.recorder.all() {
        if let Seen::Reply { call_id, .. } = seen {
            *answers.entry(call_id).or_default() += 1;
        }
    }
    assert_eq!(answers.len(), THREADS * CALLS);
    assert!(answers.values().all(|count| *count == 1));
}

#[test]
fn an_unknown_command_and_bad_arguments_answer_with_an_error() {
    let client = Client::start();
    assert_invalid(&client.call("no_such_command", json!({})).unwrap_err(), "no_such_command");
    assert_invalid(&client.call("get_status", json!({})).unwrap_err(), "repoPath");
    let bad: [&[u8]; 3] = [b"{nope", b"[1, 2]", b"\xff\xfe"];
    for args in bad {
        let call_id = client.send(BridgeCall {
            command: b"window_startup".to_vec(),
            args: args.to_vec(),
            ..BridgeCall::default()
        });
        assert_invalid(&client.recorder.answer(call_id).unwrap_err(), "not a JSON object");
    }
    let call_id = client.send(BridgeCall { command: b"\xff".to_vec(), ..BridgeCall::default() });
    assert_invalid(&client.recorder.answer(call_id).unwrap_err(), "command is not UTF-8");
}

#[test]
fn no_arguments_read_as_an_empty_object() {
    let client = Client::start();
    let call_id = client.send(BridgeCall { command: b"window_startup".to_vec(), ..BridgeCall::default() });
    assert_eq!(client.recorder.answer(call_id).unwrap()["label"], "");
}

#[test]
fn a_command_that_panics_answers_with_an_error() {
    fn broken() -> AppResult<Value> {
        panic!("on purpose")
    }
    let mut reply: Reply = Box::pin(async { broken() });
    let mut context = Context::from_waker(Waker::noop());
    match poll_reply(&mut reply, &mut context) {
        Poll::Ready(Err(error)) => assert!(error.to_string().contains("stopped unexpectedly")),
        _ => panic!("expected an error"),
    }
}

#[test]
fn a_reply_of_several_megabytes_arrives_whole() {
    let _state = state_file();
    let client = Client::start();
    // Four megabytes of text that is not ASCII.
    let text = "é".repeat(2_000_000);
    client.call("save_config", json!({ "configName": "state", "value": { "big": text } })).unwrap();
    let loaded = client.call("load_config", json!({ "configName": "state" })).unwrap();
    assert!(loaded["big"] == text.as_str(), "the text came back changed");
}

#[test]
fn raw_bytes_reach_the_command() {
    let client = Client::start();
    let tab_path = if cfg!(windows) { "C:/a b/ü.txt" } else { "/a b/ü.txt" };
    let text = "línea one\n\"two\" 日本\n";
    let raw = format!("{}\n{text}", json!({ "tabPath": tab_path, "workspaceId": "w" })).into_bytes();
    let call_id = client.send(BridgeCall { command: b"unsaved_write".to_vec(), raw, ..BridgeCall::default() });
    client.recorder.answer(call_id).unwrap();
    let kept = client.call("unsaved_read", json!({ "tabPath": tab_path })).unwrap();
    assert!(kept.to_string().contains("日本"), "{kept}");
}

#[test]
fn settings_land_in_the_native_folder_and_events_keep_their_order() {
    let client = Client::start();
    for number in 0..40 {
        let patch = json!({ "set": [{ "path": ["order"], "value": number }] });
        client.call("update_config", json!({ "configName": "settings", "patch": patch })).unwrap();
    }
    let numbers: Vec<Value> = client
        .recorder
        .all()
        .into_iter()
        .filter_map(|seen| match seen {
            Seen::Event { target, window, name, payload } => {
                // For every window but the one that made the change.
                assert_eq!((target, window.as_str(), name.as_str()), (TARGET_ALL_BUT, "main", "config-changed"));
                Some(payload["patch"]["set"][0]["value"].clone())
            }
            _ => None,
        })
        .collect();
    assert_eq!(numbers, (0..40).map(Value::from).collect::<Vec<Value>>());

    let home = sandbox_home();
    assert_eq!(nibtree_cli::home::NATIVE_DIR_NAME, ".nibtree-native");
    let settings = std::fs::read_to_string(home.join(".nibtree-native").join("settings.json")).unwrap();
    assert_eq!(serde_json::from_str::<Value>(&settings).unwrap()["order"], 39);
    assert!(!home.join(".nibtree").exists());
    assert!(!home.join(".nibtree-browser").exists());
}

#[test]
fn the_merge_tool_asks_to_end_and_returns_its_code() {
    let files = ["merge", "/base", "/local", "/remote", "/merged"];
    let client = Client::start_with(&files);
    assert_eq!(client.call("get_launch_mode", json!({})).unwrap()["mode"], "mergeTool");
    client.call("cancel_mergetool", json!({})).unwrap();
    let asked = client.recorder.wait_for("exit-requested", |seen| {
        seen.iter().find_map(|item| match item {
            Seen::Event { target, name, payload, .. } if name == "exit-requested" => Some((*target, payload.clone())),
            _ => None,
        })
    });
    assert_eq!(asked, (TARGET_ALL, json!({ "code": 1 })));
    assert_eq!(client.bridge.shutdown(), 1);

    let folder = tempfile::TempDir::new().unwrap();
    let merged = folder.path().join("merged é.txt");
    let merged_path = merged.to_string_lossy().into_owned();
    let saving = Client::start_with(&["merge", "/base", "/local", "/remote", &merged_path]);
    saving.call("save_mergetool", json!({ "content": "done\n", "eol": "lf" })).unwrap();
    assert_eq!(std::fs::read_to_string(&merged).unwrap(), "done\n");
    assert_eq!(saving.bridge.shutdown(), 0);
}

/// The only test of the C functions: they hold the one core of the process.
#[test]
fn the_c_functions_live_from_an_early_call_to_one_after_the_end() {
    sandbox_home();
    let empty = NibtreeBytes { data: std::ptr::null(), length: 0 };
    let start_window = |call_id: u64| {
        let (window, command) = (NibtreeBytes::of(b"main"), NibtreeBytes::of(b"window_startup"));
        // Safety: the bytes are static or empty.
        unsafe { crate::nibtree_call(call_id, window, command, empty, empty) }
    };
    let (callbacks, context, recorder) = hooks();

    assert_eq!(crate::nibtree_prepare(), -1);
    assert_eq!(crate::nibtree_shutdown(), 0, "nothing to end yet");
    start_window(1);
    assert!(!crate::nibtree_start(NibtreeHooks { stream: None, ..callbacks }, context));
    assert!(crate::nibtree_start(callbacks, context));
    assert!(!crate::nibtree_start(callbacks, context), "it already runs");
    assert_invalid(&recorder.answer(1).unwrap_err(), "before nibtree_start");

    start_window(2);
    assert_eq!(recorder.answer(2).unwrap()["label"], "main");
    // Safety: the bytes are static or empty.
    unsafe {
        crate::nibtree_release_window(NibtreeBytes::of(b"main"));
        crate::nibtree_release_window(empty);
    }

    assert_eq!(crate::nibtree_shutdown(), 0);
    start_window(3);
    assert_invalid(&recorder.answer(3).unwrap_err(), "closing");
    assert_eq!(crate::nibtree_shutdown(), 0);
    assert_eq!(recorder.all().len(), 3, "one reply for each call");
}
