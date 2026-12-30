import SwiftUI

/// `@` and part of a file name, or `$` and part of a skill's name, just before
/// the cursor.
struct Mention: Equatable {
    /// From the sign to the cursor, in UTF-16 as text views count.
    let range: NSRange
    let query: String
    let isSkill: Bool

    /// Not inside a word, so an e-mail address is none.
    private static let file = try! NSRegularExpression(pattern: #"(?:^|[\s(\[{])(@(?:"([^"\n]*)|([^\s"]*)))$"#)
    /// Nor is a `$` in a web address.
    private static let skill = try! NSRegularExpression(pattern: #"(?:^|[\s(\[{])(\$([^\s$]*))$"#)

    /// The cursor is inside a word, for example to correct a path.
    private static let inside = try! NSRegularExpression(pattern: #"\G(?![)\]},;:.!?]*(?:\s|$))"#)

    init?(in text: String, cursor: Int, skill: Bool = false) {
        let text = text as NSString
        guard cursor <= text.length,
              Self.inside.firstMatch(in: text as String, range: NSRange(location: cursor, length: text.length - cursor)) == nil else { return nil }
        let start = max(0, cursor - 300) // Long texts are not searched on each key.
        let before = text.substring(with: NSRange(location: start, length: cursor - start))
        let pattern = skill ? Self.skill : Self.file
        guard let match = pattern.firstMatch(in: before, range: NSRange(location: 0, length: cursor - start)) else { return nil }
        let word = match.range(at: 1)
        // The last group that matched: a quoted path, a plain one or a name.
        let typed = (2..<match.numberOfRanges).map { match.range(at: $0) }.first { $0.location != NSNotFound }!
        range = NSRange(location: start + word.location, length: word.length)
        query = (before as NSString).substring(with: typed)
        isSkill = skill
    }

    /// The form that both agents read.
    static func text(for path: String) -> String { path.contains(where: \.isWhitespace) ? "@\"\(path)\"" : "@\(path)" }
}

/// The text view of a message box, for a menu that needs its cursor.
@MainActor
@Observable
final class EditorLink {
    /// Nil while text is selected or an accent is unfinished.
    var cursor: Int?
    @ObservationIgnored weak var textView: NSTextView?

    /// Raised when the account or folder changes, so that Undo brings back no
    /// skill of the earlier one.
    @ObservationIgnored var generation = 0
    /// Where `choose` left Undo steps. A new tab's is the window's, which lives on.
    @ObservationIgnored private weak var undoSteps: UndoManager?

    /// Undo crashes on a step whose target is gone.
    deinit { MainActor.assumeIsolated { undoSteps?.removeAllActions(withTarget: self) } }

    /// One Undo takes it back.
    func insert(_ word: String, replacing range: NSRange) {
        guard let textView else { return }
        let text = textView.string as NSString, end = NSMaxRange(range)
        guard end <= text.length else { return }
        let spaced = end < text.length && text.substring(with: NSRange(location: end, length: 1)) == " "
        textView.breakUndoCoalescing()
        textView.insertText(word + (spaced ? "" : " "), replacementRange: range)
        if spaced { textView.setSelectedRange(NSRange(location: textView.selectedRange().location + 1, length: 0)) }
        textView.breakUndoCoalescing()
    }

    /// Puts the skill's name in place of `range` and takes the skill. The same
    /// Undo takes back both.
    func choose(_ skill: Skill, replacing range: NSRange, in chosen: Binding<[Skill]>) {
        let earlier = chosen.wrappedValue.first { $0.name == skill.name }
        insert("$" + skill.name, replacing: range)
        chosen.wrappedValue = chosen.wrappedValue.choosing(skill)
        registerUndo(of: skill.name, back: earlier, forth: skill, in: chosen, generation)
    }

    private func registerUndo(of name: String, back: Skill?, forth: Skill?, in chosen: Binding<[Skill]>, _ made: Int) {
        undoSteps = textView?.undoManager
        undoSteps?.registerUndo(withTarget: self) { link in
            MainActor.assumeIsolated {
                guard link.generation == made else { return }
                let others = chosen.wrappedValue.filter { $0.name != name }
                chosen.wrappedValue = back.map(others.choosing) ?? others
                link.registerUndo(of: name, back: forth, forth: back, in: chosen, made)
            }
        }
    }
}

/// The files of the projects, without those that Git ignores.
actor ProjectFiles {
    static let shared = ProjectFiles()

    private struct Index {
        let paths: [String]
        /// Lower case, for a fast search.
        let keys: [ContiguousArray<CChar>]

        init(_ paths: [String]) {
            self.paths = paths
            keys = paths.map(Self.key)
        }
        static func key(_ text: String) -> ContiguousArray<CChar> { text.precomposedStringWithCanonicalMapping.lowercased().utf8CString }
    }
    /// ponytail: kept until the app quits, one for each project where `@` was typed.
    private var indexes: [String: Index] = [:]

    /// Reads the list again, which finds what the agent just created.
    func refresh(_ directory: String) async {
        if let paths = await Self.list(directory) { indexes[directory] = Index(paths) }
    }

    /// Hits in the name come first, then shorter paths.
    func matches(_ query: String, in directory: String, limit: Int = 50) -> [String] {
        guard let index = indexes[directory] else { return [] }
        let query = Index.key(query)
        var hits: [(rank: Int, length: Int, place: Int)] = []
        query.withUnsafeBufferPointer { query in
            for (place, key) in index.keys.enumerated() {
                key.withUnsafeBufferPointer { key in
                    let path = key.baseAddress!, name = strrchr(path, 47).map { UnsafePointer($0) + 1 } ?? path
                    if let hit = strstr(name, query.baseAddress!) {
                        hits.append((UnsafePointer(hit) == name ? 0 : 1, key.count, place))
                    } else if strstr(path, query.baseAddress!) != nil {
                        hits.append((2, key.count, place))
                    }
                }
            }
        }
        return hits.sorted { ($0.rank, $0.length, index.paths[$0.place]) < ($1.rank, $1.length, index.paths[$1.place]) }
            .prefix(limit).map { index.paths[$0.place] }
    }

    /// Nil when Git fails: a list with ignored files would be wrong.
    static func list(_ directory: String) async -> [String]? {
        guard let git = ExecutableLocator.find("git") else { return await walk(directory) }
        let environment = ProcessInfo.processInfo.environment.merging(["LC_ALL": "C", "GIT_OPTIONAL_LOCKS": "0"]) { $1 }
        // Without the monitor, which is a program that the project can choose.
        @Sendable func run(_ options: String...) async -> ProcessRunner.Output? {
            try? await ProcessRunner.run(git, ["-C", directory, "-c", "core.fsmonitor=false", "ls-files", "-z"] + options, environment: environment)
        }
        async let all = run("--cached", "--others", "--exclude-standard"), deleted = run("--deleted")
        guard let all = await all, let deleted = await deleted else { return nil }
        guard all.status == 0 else { return all.stderr.contains("not a git repository") ? await walk(directory) : nil }
        let gone = Set(deleted.stdout.split(separator: "\0"))
        var seen = Set<Substring>() // A file in a merge conflict is listed several times.
        return all.stdout.split(separator: "\0").filter { !gone.contains($0) && seen.insert($0).inserted }.map(String.init)
    }

    /// ponytail: the first 50,000 files of a project without Git.
    private static func walk(_ directory: String) async -> [String] {
        await Task.detached {
            guard let files = FileManager.default.enumerator(atPath: directory) else { return [] }
            var found: [String] = []
            while found.count < 50_000, let path = files.nextObject() as? String {
                let isFolder = files.fileAttributes?[.type] as? FileAttributeType == .typeDirectory
                if (path as NSString).lastPathComponent.hasPrefix(".") {
                    if isFolder { files.skipDescendants() }
                } else if !isFolder {
                    found.append(path)
                }
            }
            return found
        }.value
    }
}
