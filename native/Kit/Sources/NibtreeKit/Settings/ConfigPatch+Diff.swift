// What a window changed in a settings file, and what another one did (`src/lib/stores/configPatch.ts`). Each window
// sends only its own changes, by key path, so it never writes back what another window has changed since.

/// A settings file's content.
typealias ConfigFile = [String: JSONValue]

extension ConfigPatch {
    var isEmpty: Bool {
        self.set.isEmpty && self.remove.isEmpty
    }

    /// Objects are compared key by key, so that two windows changing two entries of one both keep theirs. Everything
    /// else is set whole.
    static func diff(from base: ConfigFile, to next: ConfigFile) -> ConfigPatch {
        var (sets, removals): ([ConfigPatchSet], [[String]]) = ([], [])
        func walk(_ before: ConfigFile, _ after: ConfigFile, at path: [String]) {
            removals += before.keys.filter { after[$0] == nil }.sorted().map { path + [$0] }
            for (key, value) in after.sorted(by: { $0.key < $1.key }) where before[key] != value {
                if case .object(let previous)? = before[key], case .object(let fields) = value {
                    walk(previous, fields, at: path + [key])
                } else {
                    sets.append(ConfigPatchSet(path: path + [key], value: value))
                }
            }
        }
        walk(base, next, at: [])
        return ConfigPatch(set: sets, remove: removals)
    }

    /// The file with this patch, as the core applies it: what goes away first.
    func applied(to file: ConfigFile) -> ConfigFile {
        var result = JSONValue.object(file)
        for path in remove {
            result = result.removing(path[...])
        }
        for change in set where !change.path.isEmpty || change.value.fields != nil {
            result = result.setting(change.value, at: change.path[...])
        }
        return result.fields ?? [:]
    }

    /// Without the changes under these keys of the file.
    func without(_ keys: Set<String>) -> ConfigPatch {
        let isKept = { (path: [String]) in path.first.map { !keys.contains($0) } ?? true }
        return ConfigPatch(set: set.filter { isKept($0.path) }, remove: remove.filter(isKept))
    }

    /// This patch came from another window. `base` is what this window last wrote or heard of, `local` what it holds.
    /// Gives both as they are now: what this window has not written yet stays on top.
    func rebased(base: ConfigFile, local: ConfigFile) -> (base: ConfigFile, local: ConfigFile) {
        let pending = ConfigPatch.diff(from: base, to: local)
        let heard = applied(to: base)
        return (heard, pending.applied(to: heard))
    }
}

extension JSONValue {
    /// The value set at a path; what is on the way and no object becomes one.
    fileprivate func setting(_ value: JSONValue, at path: ArraySlice<String>) -> JSONValue {
        guard let key = path.first else {
            return value
        }
        var object = fields ?? [:]
        object[key] = (object[key] ?? .object([:])).setting(value, at: path.dropFirst())
        return .object(object)
    }

    fileprivate func removing(_ path: ArraySlice<String>) -> JSONValue {
        guard let key = path.first, var object = fields, let old = object[key] else {
            return self
        }
        object[key] = path.count == 1 ? nil : old.removing(path.dropFirst())
        return .object(object)
    }
}
