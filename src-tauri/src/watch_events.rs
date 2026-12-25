//! The system's file watcher as `watcher.rs` uses it, one step before `notify-debouncer-full` gathers its events.
//!
//! macOS tells of a path with everything that happened to it lately: a folder made some seconds ago and deleted now
//! arrives as "created" and "removed" at once. The debouncer takes the two for something that never was, and drops
//! them with every event below the folder, so a deleted repository stayed in the window. Of the two only the end is
//! still true: a "created" for a path that is gone is left out here.

#[cfg(any(target_os = "macos", test))]
use notify_debouncer_full::notify::{Event, EventKind};

/// Linux and Windows tell of each step on its own.
#[cfg(not(target_os = "macos"))]
pub type SystemWatcher = notify_debouncer_full::notify::RecommendedWatcher;

#[cfg(target_os = "macos")]
pub use macos::SystemWatcher;

#[cfg(target_os = "macos")]
mod macos {
    use std::path::Path;

    use notify_debouncer_full::notify::{
        Config, Event, EventHandler, RecommendedWatcher, RecursiveMode, Result, Watcher, WatcherKind,
    };

    pub struct SystemWatcher(RecommendedWatcher);

    impl Watcher for SystemWatcher {
        fn new<F: EventHandler>(mut event_handler: F, config: Config) -> Result<Self> {
            let handler = move |event: Result<Event>| {
                if !event.as_ref().is_ok_and(super::creates_what_is_gone) {
                    event_handler.handle_event(event);
                }
            };
            RecommendedWatcher::new(handler, config).map(SystemWatcher)
        }

        fn watch(&mut self, path: &Path, recursive_mode: RecursiveMode) -> Result<()> {
            self.0.watch(path, recursive_mode)
        }

        fn unwatch(&mut self, path: &Path) -> Result<()> {
            self.0.unwatch(path)
        }

        fn kind() -> WatcherKind {
            RecommendedWatcher::kind()
        }
    }
}

#[cfg(any(target_os = "macos", test))]
fn creates_what_is_gone(event: &Event) -> bool {
    matches!(event.kind, EventKind::Create(_)) && event.paths.iter().all(|path| path.symlink_metadata().is_err())
}

#[cfg(test)]
mod tests {
    use notify_debouncer_full::notify::event::{CreateKind, Event, EventKind, RemoveKind};

    use super::creates_what_is_gone;
    use crate::test_support::TestDir;

    #[test]
    fn only_a_creation_whose_path_is_gone_is_left_out() {
        let dir = TestDir::new();
        dir.write("here/file.txt", "text");
        let event = |kind, path: &str| Event::new(kind).add_path(dir.file(path));
        assert!(creates_what_is_gone(&event(EventKind::Create(CreateKind::Folder), "gone")));
        assert!(!creates_what_is_gone(&event(EventKind::Create(CreateKind::Folder), "here")));
        assert!(!creates_what_is_gone(&event(EventKind::Remove(RemoveKind::Folder), "gone")));
    }

    #[cfg(target_os = "macos")]
    mod macos {
        use std::io::Write;
        use std::path::{Path, PathBuf};
        use std::sync::{Arc, Mutex};
        use std::thread::sleep;
        use std::time::Duration;

        use notify_debouncer_full::notify::{
            recommended_watcher, Config, Event, EventKind, RecommendedWatcher, RecursiveMode, Result, Watcher,
        };
        use notify_debouncer_full::{new_debouncer_opt, DebounceEventResult, Debouncer, NoCache};

        use crate::test_support::TestDir;
        use crate::watch_events::SystemWatcher;

        type Seen = Arc<Mutex<Vec<(EventKind, PathBuf)>>>;

        fn debounced<W: Watcher>(root: &Path, seen: &Seen) -> Debouncer<W, NoCache> {
            let seen = seen.clone();
            let handler = move |result: DebounceEventResult| {
                for event in result.unwrap_or_default() {
                    seen.lock().unwrap().push((event.kind, event.paths[0].clone()));
                }
            };
            let mut debouncer =
                new_debouncer_opt::<_, W, _>(Duration::from_millis(300), None, handler, NoCache, Config::default())
                    .unwrap();
            debouncer.watch(root, RecursiveMode::Recursive).unwrap();
            debouncer
        }

        /// Straight to the log, also when the test passes, with the bytes of each path: an accent has two forms.
        fn print(title: &str, seen: &Seen) {
            let mut log = std::io::stderr();
            for (kind, path) in seen.lock().unwrap().iter() {
                let bytes = path.as_os_str().as_encoded_bytes().escape_ascii();
                writeln!(log, "WATCH {title}: {kind:?} {bytes}").unwrap();
            }
        }

        /// Deletes the folder `gone`, `age` after it was made, while `root` is watched, and tells whether its end
        /// came through.
        fn end_is_told(title: &str, root: &Path, gone: &Path, age: Duration) -> bool {
            std::fs::create_dir_all(gone.join(".git")).unwrap();
            std::fs::write(gone.join(".git/HEAD"), "ref: refs/heads/main\n").unwrap();
            let (raw, library, ours) = (Seen::default(), Seen::default(), Seen::default());
            let raw_seen = raw.clone();
            let mut raw_watcher = recommended_watcher(move |event: Result<Event>| {
                let event = event.unwrap();
                raw_seen.lock().unwrap().push((event.kind, event.paths[0].clone()));
            })
            .unwrap();
            raw_watcher.watch(root, RecursiveMode::Recursive).unwrap();
            let _library = debounced::<RecommendedWatcher>(root, &library);
            let _ours = debounced::<SystemWatcher>(root, &ours);
            sleep(age);
            std::fs::write(gone.join("written.txt"), "1").unwrap();
            sleep(Duration::from_millis(800));
            std::fs::remove_dir_all(gone).unwrap();
            sleep(Duration::from_millis(1500));
            print(&format!("{title}, raw"), &raw);
            print(&format!("{title}, debounced by the library"), &library);
            print(&format!("{title}, debounced here"), &ours);
            let ours = ours.lock().unwrap();
            ours.iter().any(|(kind, path)| matches!(kind, EventKind::Remove(_)) && path == gone)
        }

        #[test]
        fn the_end_of_a_new_folder_is_told() {
            let cases = [("plain", 0), ("plain", 3000), ("repo é", 0)];
            let missed: Vec<String> = std::thread::scope(|scope| {
                let inside = cases.map(|(name, age)| {
                    scope.spawn(move || {
                        let dir = TestDir::new();
                        let root = dir.file("workspace");
                        let title = format!("{name} after {age} ms");
                        (!end_is_told(&title, &root, &root.join(name), Duration::from_millis(age))).then_some(title)
                    })
                });
                let itself = scope.spawn(|| {
                    let dir = TestDir::new();
                    let root = dir.file("workspace é");
                    let title = "the watched folder itself".to_string();
                    (!end_is_told(&title, &root, &root, Duration::ZERO)).then_some(title)
                });
                inside.into_iter().chain([itself]).filter_map(|case| case.join().unwrap()).collect()
            });
            assert_eq!(missed, Vec::<String>::new());
        }
    }
}
