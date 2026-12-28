//! Git reads the paths it is given as patterns: `[id].ts` is also `i.ts`, and a leading `:` is
//! magic. The files here have such names, beside files that the pattern would take too.

use super::commit_options::CommitOptions;
use super::merge::{self, Side};
use super::{shelf, status};
use crate::git::history;
use crate::git::status::FOLD_PATHS_FROM;
use crate::merge::model::Eol;
use crate::test_support::{block_on, TestRepo};

fn strings(values: &[&str]) -> Vec<String> {
    values.iter().map(|value| value.to_string()).collect()
}

/// The names to act on, and the ones their patterns match. Windows allows neither `*` nor `:`.
#[cfg(not(windows))]
const NAMED: &[&str] = &["[id].ts", "a*.txt", ":x.txt"];
#[cfg(windows)]
const NAMED: &[&str] = &["[id].ts"];
const OTHERS: &[&str] = &["ab.txt", "d.ts", "i.ts", "x.txt"];

/// All of them are committed, then changed.
fn changed_repo() -> TestRepo {
    let repo = TestRepo::new();
    for file_path in NAMED.iter().chain(OTHERS) {
        repo.write(file_path, "base\n");
    }
    repo.commit_all("base");
    for file_path in NAMED.iter().chain(OTHERS) {
        repo.write(file_path, "changed\n");
    }
    repo
}

fn staged(repo: &TestRepo) -> Vec<String> {
    let names = repo.git(&["diff", "--cached", "--name-only", "-z"]);
    names.split('\0').filter(|name| !name.is_empty()).map(str::to_string).collect()
}

fn sorted(values: &[&str]) -> Vec<String> {
    let mut sorted = strings(values);
    sorted.sort();
    sorted
}

#[test]
fn stage_and_unstage_take_only_the_named_files() {
    let repo = changed_repo();
    block_on(status::stage_files(repo.path_string(), strings(NAMED))).unwrap();
    assert_eq!(staged(&repo), sorted(NAMED));

    repo.git(&["add", "-A"]);
    block_on(status::unstage_files(repo.path_string(), strings(NAMED))).unwrap();
    assert_eq!(staged(&repo), sorted(OTHERS));
}

#[test]
fn unstage_without_a_commit_takes_only_the_named_files() {
    let repo = TestRepo::new();
    for file_path in NAMED.iter().chain(OTHERS) {
        repo.write(file_path, "new\n");
    }
    repo.git(&["add", "-A"]);
    block_on(status::unstage_files(repo.path_string(), strings(NAMED))).unwrap();
    let left = repo.git(&["ls-files", "-z"]);
    let left: Vec<&str> = left.split('\0').filter(|name| !name.is_empty()).collect();
    assert_eq!(left, OTHERS);
}

#[test]
fn discard_and_rollback_keep_what_the_pattern_matches() {
    let repo = changed_repo();
    block_on(status::discard_files(repo.path_string(), strings(NAMED), Vec::new())).unwrap();
    for file_path in NAMED {
        assert_eq!(repo.read_text(file_path), "base\n", "{file_path}");
    }
    for file_path in OTHERS {
        assert_eq!(repo.read_text(file_path), "changed\n", "{file_path}");
    }

    let repo = changed_repo();
    block_on(status::rollback_files(repo.path_string(), strings(NAMED), false)).unwrap();
    for file_path in OTHERS {
        assert_eq!(repo.read_text(file_path), "changed\n", "{file_path}");
    }
}

#[test]
fn a_folded_folder_still_takes_all_in_it() {
    let repo = TestRepo::new();
    repo.write("[slug]/keep.ts", "base\n");
    repo.write("s/other.ts", "base\n");
    repo.commit_all("base");
    let mut chosen: Vec<String> = (0..FOLD_PATHS_FROM).map(|index| format!("[slug]/new/{index}.ts")).collect();
    chosen.push("[slug]/keep.ts".to_string());
    for file_path in &chosen {
        repo.write(file_path, "changed\n");
    }
    repo.write("s/other.ts", "changed\n");
    block_on(status::stage_files(repo.path_string(), chosen.clone())).unwrap();
    chosen.sort();
    assert_eq!(staged(&repo), chosen);
    block_on(status::unstage_files(repo.path_string(), chosen)).unwrap();
    assert!(staged(&repo).is_empty());
}

#[test]
fn committing_files_takes_only_the_named_ones() {
    let repo = changed_repo();
    let options = Some(CommitOptions::default());
    block_on(status::commit_files(repo.path_string(), strings(NAMED), "named\n".to_string(), false, options)).unwrap();
    let committed = repo.git(&["show", "--name-only", "--format=", "-z", "HEAD"]);
    let committed: Vec<&str> = committed.split('\0').filter(|name| !name.is_empty()).collect();
    assert_eq!(strings(&committed), sorted(NAMED));
}

/// `git --literal-pathspecs commit` would hand the option on, and a hook's own `git add '*.js'` adds nothing then.
#[test]
#[cfg(unix)]
fn a_commit_hook_can_still_use_patterns() {
    use std::os::unix::fs::PermissionsExt;
    let repo = changed_repo();
    let hook = repo.path.parent().expect("repo parent").join("hooks/pre-commit");
    std::fs::write(&hook, "#!/bin/sh\nexec git ls-files --error-unmatch '*.ts'\n").unwrap();
    std::fs::set_permissions(&hook, std::fs::Permissions::from_mode(0o755)).unwrap();
    let options = Some(CommitOptions::default());
    block_on(status::commit_files(repo.path_string(), strings(NAMED), "hooked\n".to_string(), false, options)).unwrap();
    assert_eq!(repo.head_message().trim(), "hooked");
}

#[test]
fn the_history_of_a_file_is_only_its_own() {
    let repo = changed_repo();
    repo.git(&["checkout", "-q", "--", "."]);
    repo.write("i.ts", "changed\n");
    repo.commit_all("another file");
    assert_eq!(history::file_history(&repo.path, "[id].ts", 0, 10).unwrap().len(), 1);
}

#[test]
fn resolving_a_conflict_stages_only_that_file() {
    let repo = changed_repo();
    repo.git(&["checkout", "-q", "--", "."]);
    repo.branch("feature");
    repo.checkout("feature");
    repo.write("[id].ts", "theirs\n");
    repo.commit_all("theirs");
    repo.checkout("main");
    repo.write("[id].ts", "ours\n");
    repo.commit_all("ours");
    repo.merge_expecting_conflict("feature");
    repo.write("i.ts", "changed\n");

    let named = strings(&["[id].ts"]);
    block_on(merge::accept_side(repo.path_string(), named, Side::Theirs)).unwrap();
    assert_eq!(staged(&repo), strings(&["[id].ts"]));
    assert_eq!(repo.read_text("[id].ts"), "theirs\n");
    let content = "both\n".to_string();
    block_on(merge::save_resolution(repo.path_string(), "[id].ts".to_string(), content, Eol::Lf)).unwrap();
    assert_eq!(staged(&repo), strings(&["[id].ts"]));
    assert_eq!(repo.read_text("i.ts"), "changed\n");
}

#[test]
fn shelving_takes_only_the_named_files() {
    let repo = changed_repo();
    block_on(shelf::shelve_changes(repo.path_string(), "named".to_string(), strings(NAMED), false)).unwrap();
    for file_path in NAMED {
        assert_eq!(repo.read_text(file_path), "base\n", "{file_path}");
    }
    for file_path in OTHERS {
        assert_eq!(repo.read_text(file_path), "changed\n", "{file_path}");
    }
}

/// What a link leads to stays, and a link that leads nowhere goes too.
#[test]
#[cfg(unix)]
fn discarding_a_link_keeps_what_it_leads_to() {
    let repo = TestRepo::new();
    repo.write("kept/inside.txt", "inside\n");
    repo.commit_all("base");
    std::os::unix::fs::symlink("kept", repo.file("to-folder")).unwrap();
    std::os::unix::fs::symlink("nowhere", repo.file("to-nothing")).unwrap();
    let links = strings(&["to-folder", "to-nothing"]);
    block_on(status::discard_files(repo.path_string(), Vec::new(), links)).unwrap();
    assert_eq!(repo.porcelain(), "");
    assert_eq!(repo.read_text("kept/inside.txt"), "inside\n");
}
