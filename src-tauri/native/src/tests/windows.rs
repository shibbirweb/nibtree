//! The window calls: what comes back at the next start, whatever the order in which windows close and the app quits.

use serde_json::{json, Value};
use tempfile::TempDir;

use super::support::{state_file, Client};

/// A screen of 1440 by 900 points, the first one.
fn screens() -> Value {
    json!([{ "x": 0.0, "y": 0.0, "width": 1440.0, "height": 900.0 }])
}

fn restore(client: &Client) -> Value {
    client.call("native_window_restore", json!({ "screens": screens(), "launchFolder": false })).unwrap()
}

/// A client as at the very first start.
fn first_start() -> Client {
    let client = Client::start();
    client.call("save_config", json!({ "configName": "state", "value": {} })).unwrap();
    restore(&client);
    client
}

fn call_in(client: &Client, window_label: &str, command_name: &str, args: Value) -> Value {
    client.recorder.answer(client.send_in(window_label, command_name, args)).unwrap()
}

fn show(client: &Client, window_label: &str, folder_path: &str) {
    let args = json!({ "folderPaths": [folder_path], "workspaceFile": null, "title": "a title" });
    call_in(client, window_label, "native_window_shown", args);
}

fn open(client: &Client, from: &str, folder_paths: &[&str]) -> Value {
    call_in(client, from, "native_window_open", json!({ "folderPaths": folder_paths, "workspaceFile": null }))
}

fn move_to(client: &Client, window_label: &str, x: f64, y: f64) {
    let bounds = json!({ "x": x, "y": y, "width": 1200.0, "height": 800.0 });
    call_in(client, window_label, "native_window_moved", json!({ "bounds": bounds }));
}

/// The folders of each window that the file would bring back.
fn saved(client: &Client) -> Value {
    let state = client.call("load_config", json!({ "configName": "state" })).unwrap();
    let windows = state["windows"].as_array().cloned().unwrap_or_default();
    Value::Array(windows.iter().map(|window| window["folders"].clone()).collect())
}

fn folder(parent: &TempDir, name: &str) -> String {
    let folder = parent.path().join(name);
    std::fs::create_dir_all(&folder).unwrap();
    folder.to_string_lossy().replace('\\', "/")
}

#[test]
fn windows_come_back_in_their_places_and_one_off_the_screen_in_the_middle() {
    let _state = state_file();
    let parent = TempDir::new().unwrap();
    let (first, second) = (folder(&parent, "öne 日本"), folder(&parent, "two"));
    let client = first_start();
    show(&client, "main", &first);
    move_to(&client, "main", 40.0, 60.0);
    let opened = open(&client, "main", &[&second]);
    assert_eq!(opened["existing"], false);
    assert_eq!(opened["window"]["label"], "window-2");
    assert_eq!(opened["window"]["open"]["folderPaths"], json!([second]));
    assert_eq!(opened["window"]["position"], json!({ "x": 68.0, "y": 88.0 }));
    assert_eq!(opened["window"]["size"], Value::Null);
    // It closes with the app before it told what it shows: what it was opened for counts.
    move_to(&client, "window-2", 5000.0, 60.0);
    call_in(&client, "main", "native_window_quit", json!({}));

    let again = Client::start();
    let windows = restore(&again);
    let size = json!({ "width": 1200.0, "height": 800.0 });
    assert_eq!(
        windows,
        json!([
            {
                "label": "main",
                "open": { "folderPaths": [first], "workspaceFile": null },
                "position": { "x": 40.0, "y": 60.0 },
                "size": size,
            },
            {
                "label": "window-2",
                "open": { "folderPaths": [second], "workspaceFile": null },
                "position": null,
                "size": size,
            },
        ])
    );
}

#[test]
fn a_folder_on_the_command_line_and_the_setting_bring_nothing_back() {
    let _state = state_file();
    let client = first_start();
    show(&client, "main", "/a");
    call_in(&client, "main", "native_window_quit", json!({}));
    let only_main = json!([{ "label": "main", "open": null, "position": null, "size": null }]);

    let args = json!({ "screens": screens(), "launchFolder": true });
    assert_eq!(Client::start().call("native_window_restore", args).unwrap(), only_main);
    assert_eq!(restore(&Client::start())[0]["open"]["folderPaths"], json!(["/a"]));

    let set = |value: bool| {
        let patch = json!({ "set": [{ "path": ["reopenWindows"], "value": value }] });
        client.call("update_config", json!({ "configName": "settings", "patch": patch })).unwrap();
    };
    set(false);
    let windows = restore(&Client::start());
    set(true);
    assert_eq!(windows, only_main);
}

#[test]
fn the_last_window_closed_is_kept_for_the_next_start() {
    let _state = state_file();
    let client = first_start();
    show(&client, "main", "/a");
    open(&client, "main", &["/b"]);
    call_in(&client, "main", "native_window_closed", json!({}));
    client.bridge.release_window("main");
    assert_eq!(saved(&client), json!([["/b"]]));
    call_in(&client, "window-2", "native_window_closed", json!({}));
    assert_eq!(saved(&client), json!([["/b"]]));
    client.bridge.release_window("window-2");
    call_in(&client, "window-2", "native_window_quit", json!({}));
    assert_eq!(saved(&client), json!([["/b"]]));
}

#[test]
fn every_window_open_at_quit_is_kept_and_nothing_is_saved_after_it() {
    let _state = state_file();
    let client = first_start();
    show(&client, "main", "/a");
    open(&client, "main", &["/b"]);
    open(&client, "main", &[]);
    // Without waiting for the answers in between, as a person closes one window and quits.
    let closing = client.send_in("window-3", "native_window_closed", json!({}));
    call_in(&client, "main", "native_window_quit", json!({}));
    client.recorder.answer(closing).unwrap();
    assert_eq!(saved(&client), json!([["/a"], ["/b"]]));
    call_in(&client, "main", "native_window_closed", json!({}));
    client.bridge.release_window("main");
    show(&client, "window-2", "/c");
    call_in(&client, "main", "native_window_quit", json!({}));
    assert_eq!(saved(&client), json!([["/a"], ["/b"]]));
}

#[test]
fn a_window_that_closed_while_it_opened_a_folder_stays_out_of_the_book() {
    let _state = state_file();
    let client = first_start();
    let folder_args = json!({ "folderPaths": ["/late"], "workspaceFile": null });
    assert_eq!(open(&client, "main", &[])["window"]["label"], "window-2");
    call_in(&client, "window-2", "native_window_closed", json!({}));
    show(&client, "window-2", "/late");
    assert_eq!(call_in(&client, "main", "native_window_owner", folder_args), Value::Null);
    assert_eq!(saved(&client), json!([[]]));
    // Its label is not used again.
    assert_eq!(open(&client, "main", &[])["window"]["label"], "window-3");
}

#[test]
fn a_folder_that_is_open_elsewhere_has_an_owner() {
    let _state = state_file();
    let parent = TempDir::new().unwrap();
    let outer = folder(&parent, "outer");
    let inner = folder(&parent, "outer/inner");
    let client = first_start();
    show(&client, "main", &outer);
    let owner = |from: &str, folder_path: &str| {
        let args = json!({ "folderPaths": [folder_path], "workspaceFile": null });
        call_in(&client, from, "native_window_owner", args)
    };
    assert_eq!(owner("window-2", &format!("{outer}/inner/..")), "main");
    assert_eq!(owner("main", &outer), Value::Null, "never the window that asks");
    assert_eq!(owner("window-2", &inner), Value::Null, "a folder inside an open one is another folder");

    let existing = open(&client, "main", &[&outer]);
    assert_eq!((&existing["existing"], &existing["window"]["label"]), (&json!(true), &json!("main")));
    // Two at once make one window.
    let args = json!({ "folderPaths": [inner], "workspaceFile": null });
    let calls = [(); 2].map(|()| client.send_in("main", "native_window_open", args.clone()));
    let answers = calls.map(|call_id| client.recorder.answer(call_id).unwrap());
    assert_eq!(answers[0]["window"]["label"], "window-2");
    assert_eq!(answers[1]["window"]["label"], "window-2");
    assert_ne!(answers[0]["existing"], answers[1]["existing"]);
}

#[test]
fn window_calls_are_checked_and_no_commands_of_the_other_apps() {
    let client = Client::start();
    let error = client.call("native_window_open", json!({ "folderPaths": 3 })).unwrap_err();
    super::assert_invalid(&error, "window call");
    super::assert_invalid(&client.call("native_window_other", json!({})).unwrap_err(), "native_window_other");
    let merging = Client::start_with(&["merge", "/base", "/local", "/remote", "/merged"]);
    let refused = merging.call("native_window_open", json!({ "folderPaths": [] })).unwrap_err();
    super::assert_invalid(&refused, "while merging");
    assert_eq!(restore(&merging)[0]["open"], Value::Null);
}
