/// One `list_directories` call: the folders asked for, by their absolute paths, and its answer.
struct FolderAnswer: Sendable {
    let root: String
    let dirPaths: [String]
    /// In the order of `dirPaths`; nil when the whole call failed.
    var listings: [FolderListing]?
    /// Why it failed, because the workspace folder itself is gone for example.
    var error: String?
}

/// What is asked of the core for the Files panel (`src/lib/views/files/folderListings.ts`). Paths here are absolute;
/// the core takes them inside each workspace folder.
enum FolderListings {
    struct Group: Equatable, Sendable {
        let root: String
        var dirPaths: [String]
    }

    /// The folders by the workspace folder that holds them, each once; what is outside of all is left out.
    static func groups(_ dirPaths: [String], folderOf: (String) -> String?) -> [Group] {
        var groups: [Group] = []
        var seen: Set<PathKey> = []
        for dirPath in dirPaths where seen.insert(PathKey(dirPath)).inserted {
            guard let root = folderOf(dirPath) else {
                continue
            }
            if let index = groups.firstIndex(where: { WorkspacePaths.isSame($0.root, root) }) {
                groups[index].dirPaths.append(dirPath)
            } else {
                groups.append(Group(root: root, dirPaths: [dirPath]))
            }
        }
        return groups
    }

    /// The stamps to send: only a folder that is still held can be answered with "unchanged".
    static func known(
        in group: Group, stamps: [PathKey: String], children: [PathKey: [TreeEntry]]
    ) -> [String: String] {
        var known: [String: String] = [:]
        for dirPath in group.dirPaths {
            let key = PathKey(dirPath)
            guard let stamp = stamps[key], children[key] != nil else {
                continue
            }
            let path = WorkspacePaths.relative(to: group.root, dirPath)
            // Of two spellings that a `String` takes for one, the second is just read again.
            if known[path] == nil {
                known[path] = stamp
            }
        }
        return known
    }
}

extension FileTree {
    /// Takes the answers in one step. False when nothing is different after it, so that nothing is drawn for a refresh
    /// without news. `isCurrent` is false for a folder whose answer is out of date; `stamps` forgets the folders that
    /// are not held anymore.
    mutating func apply(
        _ answers: [FolderAnswer], stamps: inout [PathKey: String], isCurrent: (String) -> Bool
    ) -> Bool {
        var isChanged = false
        for answer in answers {
            for (index, dirPath) in answer.dirPaths.enumerated() where isCurrent(dirPath) {
                let listings = answer.listings ?? []
                let found = listings.indices.contains(index) ? listings[index] : nil
                if take(found, of: dirPath, from: answer, stamps: &stamps) {
                    isChanged = true
                }
            }
        }
        stamps = stamps.filter { children[$0.key] != nil }
        return isChanged
    }

    private mutating func take(
        _ found: FolderListing?, of dirPath: String, from answer: FolderAnswer, stamps: inout [PathKey: String]
    ) -> Bool {
        let key = PathKey(dirPath)
        let isRoot = WorkspacePaths.isSame(dirPath, answer.root)
        guard let listing = found, answer.error == nil, listing.error == nil else {
            stamps[key] = nil
            // A folder that is gone goes from the tree; for a workspace folder it says why.
            return isRoot ? setRootError(answer.error ?? found?.error ?? "No answer", of: key) : drop(key)
        }
        var isChanged = isRoot && setRootError(nil, of: key)
        // Another answer may have come since this one was asked for: what is held keeps its own stamp then.
        guard !listing.unchanged else {
            return isChanged
        }
        stamps[key] = listing.stamp
        let entries = listing.entries.map { entry in
            TreeEntry(
                name: entry.name, path: WorkspacePaths.join(dirPath, entry.name), isDir: entry.isDir,
                ignored: entry.ignored, isRepo: entry.isRepo)
        }
        if children[key] != entries {
            children[key] = entries
            isChanged = true
        }
        return setTruncated(listing.truncated, key) || isChanged
    }

    private mutating func setRootError(_ reason: String?, of key: PathKey) -> Bool {
        guard rootErrors[key] != reason else {
            return false
        }
        rootErrors[key] = reason
        return true
    }

    private mutating func setTruncated(_ isTruncated: Bool, _ key: PathKey) -> Bool {
        guard truncated.contains(key) != isTruncated else {
            return false
        }
        if isTruncated {
            truncated.insert(key)
        } else {
            truncated.remove(key)
        }
        return true
    }

    private mutating func drop(_ key: PathKey) -> Bool {
        let hadListing = children.removeValue(forKey: key) != nil
        let wasOpen = expanded.remove(key) != nil
        return setTruncated(false, key) || hadListing || wasOpen
    }
}
