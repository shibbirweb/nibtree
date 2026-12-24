//! Streams, watchers and what ends with a window, in a folder whose name has spaces and letters outside ASCII.

use std::path::{Path, PathBuf};
use std::time::Duration;

use serde_json::json;
use tempfile::TempDir;

use super::support::{Client, Seen};
use crate::hooks::TARGET_WINDOW;

const FILE_NAME: &str = "naïve 文件 🌱.txt";

/// A new repository, its folder for the test's own writes and its path as a command gets it.
fn repository(client: &Client) -> (TempDir, PathBuf, String) {
    let parent = TempDir::new().unwrap();
    let folder = parent.path().join("wörk space 日本 🌳");
    std::fs::create_dir(&folder).unwrap();
    let repo_path = folder.to_string_lossy().replace('\\', "/");
    client.call("init_repository", json!({ "folderPath": repo_path })).unwrap();
    (parent, folder, repo_path)
}

#[test]
fn paths_with_spaces_and_other_letters_work() {
    let client = Client::start();
    let (_parent, folder, repo_path) = repository(&client);
    std::fs::write(folder.join(FILE_NAME), "one\n").unwrap();
    let snapshot = client.call("get_status", json!({ "repoPath": repo_path })).unwrap();
    assert_eq!(snapshot["status"]["files"][0]["path"], FILE_NAME, "{snapshot}");
}

#[test]
fn a_json_stream_comes_with_its_number_and_before_the_reply() {
    let client = Client::start();
    let (_parent, folder, repo_path) = repository(&client);
    std::fs::write(folder.join(FILE_NAME), "a needle here\n").unwrap();
    let args = json!({
        "workspaceRoots": [repo_path],
        "searchId": 1,
        "query": "needle",
        "options": { "matchCase": false, "wholeWords": false, "regex": false },
        "results": "__CHANNEL__:7",
    });
    client.call("text_search", args).unwrap();
    let seen = client.recorder.all();
    let found = seen.iter().position(|item| match item {
        Seen::Stream { channel_id: 7, raw: false, bytes } => String::from_utf8_lossy(bytes).contains(FILE_NAME),
        _ => false,
    });
    let last_reply = seen.iter().rposition(|item| matches!(item, Seen::Reply { .. }));
    assert!(found.is_some() && found < last_reply, "{seen:?}");
}

fn repo_changes(seen: &[Seen], window_label: &str) -> usize {
    let is_change = |item: &&Seen| match item {
        Seen::Event { target, window, name, .. } => {
            *target == TARGET_WINDOW && window == window_label && name == "repo-changed"
        }
        _ => false,
    };
    seen.iter().filter(is_change).count()
}

/// Writes the file until a change of the repository arrives, at most `tries` times.
fn sees_changes(client: &Client, folder: &Path, tries: usize) -> bool {
    let before = repo_changes(&client.recorder.all(), "main");
    (0..tries).any(|number| {
        std::fs::write(folder.join(FILE_NAME), format!("{before} {number}\n")).unwrap();
        let arrived = |seen: &[Seen]| (repo_changes(seen, "main") > before).then_some(());
        client.recorder.wait_at_most(Duration::from_secs(3), arrived).is_some()
    })
}

#[test]
fn releasing_a_window_ends_its_watchers() {
    let client = Client::start();
    let (_parent, folder, repo_path) = repository(&client);
    let args = json!({ "workspaceRoot": repo_path, "repoRoots": [repo_path] });
    client.call("watch_workspace", args).unwrap();
    assert!(sees_changes(&client, &folder, 20), "the watcher reports a change");

    client.bridge.release_window("main");
    // It ends on a thread of its own, so a last change may still arrive.
    assert!((0..10).any(|_| !sees_changes(&client, &folder, 1)), "the watcher still runs");
    assert!(!sees_changes(&client, &folder, 1), "the watcher came back");
}

/// Only where a terminal is a pseudo terminal with a POSIX shell in it.
#[cfg(unix)]
#[test]
fn a_terminal_streams_raw_bytes_and_keeps_the_order_of_keys() {
    let client = Client::start();
    let output = |seen: &[Seen]| -> String {
        let bytes = seen.iter().filter_map(|item| match item {
            Seen::Stream { channel_id: 9, raw: true, bytes } => Some(bytes.as_slice()),
            _ => None,
        });
        String::from_utf8_lossy(&bytes.collect::<Vec<&[u8]>>().concat()).into_owned()
    };
    let args = json!({ "shellId": null, "cwd": null, "cols": 200, "rows": 40, "output": "__CHANNEL__:9" });
    let terminal = client.call("terminal_spawn", args).unwrap();
    client.recorder.wait_for("the prompt", |seen| (!output(seen).is_empty()).then_some(()));
    // One call for each key, without waiting for its answer, as a person types.
    for key in "printf 'x%s\\n' abcdefghijklmnopqrstuvwxyz\r".chars() {
        client.send_in("main", "terminal_write", json!({ "terminalId": terminal["terminalId"], "data": key }));
    }
    client.recorder.wait_for("the printed line", |seen| {
        output(seen).contains("xabcdefghijklmnopqrstuvwxyz").then_some(())
    });
    assert_eq!(client.bridge.shutdown(), 0);
}
