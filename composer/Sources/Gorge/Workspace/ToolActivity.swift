import Foundation

/// How a tool call ended, if it did.
enum ToolState: Equatable {
    case running, done, failed
    /// By Stop, or because the app or the agent closed.
    case stopped
}

/// What a tool call does, in one shape for both agents. Worked out when its
/// events arrive, not when it is drawn. Other tools have none.
enum ToolActivity: Equatable {
    /// One call of Codex can change several files.
    case edits([FileEdit])
    case command(String)
    /// Only reads, searches and folder listings.
    case looks([Look])
}

// MARK: Edits

struct FileEdit: Equatable {
    var path: String
    var movedTo: String?
    var deleted = false
    /// It is a new file. Known once the edit is done.
    var created = false
    /// Nil when the agent sent none, and until the edit is done.
    var diff: FileDiff?
    /// How many lines changed, when the agent told only that.
    var counts: LineCount?
}

struct LineCount: Equatable, Sendable {
    var added = 0
    var removed = 0
}

struct FileDiff: Equatable, Sendable {
    struct Line: Equatable, Sendable {
        /// `gap`: unchanged lines that the agent did not send.
        enum Kind: Sendable { case same, added, removed, gap }
        let kind: Kind
        /// In the old file for a removed line, otherwise in the new one. 0 if the
        /// agent did not say.
        var number = 0
        var text = ""
    }
    static let limit = 20

    private(set) var lines: [Line] = []
    private(set) var added = 0
    private(set) var removed = 0
    /// For the width of the numbers.
    private(set) var highest = 0
    /// The end of `lines` in a shortened card.
    private(set) var cut = 0
    var hidden: Int { added + removed + same - Self.limit }
    private var same = 0

    private mutating func add(_ kind: Line.Kind, _ number: Int = 0, _ text: String = "") {
        lines.append(Line(kind: kind, number: number, text: text))
        switch kind {
        case .same: same += 1
        case .added: added += 1
        case .removed: removed += 1
        case .gap: return
        }
        highest = max(highest, number)
        if added + removed + same <= Self.limit { cut = lines.count }
    }

    /// A new or a deleted file, from its bare content. Nil if it is empty.
    init?(content: String, _ kind: Line.Kind) {
        var texts = content.fileLines
        if texts.last?.isEmpty == true { texts.removeLast() }
        guard !texts.isEmpty else { return nil }
        for (index, text) in texts.enumerated() { add(kind, index + 1, String(text)) }
    }

    /// Where a changed place begins, and its lines with their signs.
    typealias Hunk = (old: Int, new: Int, lines: [Substring])

    /// Nil if there is nothing in it, or a line cannot be read.
    init?(hunks: [Hunk]) {
        var next: Int?
        for hunk in hunks {
            var (old, new) = (hunk.old, hunk.new)
            if let next, new > next { add(.gap) }
            for line in hunk.lines {
                let text = String(line.dropFirst())
                switch line.first {
                case "+": add(.added, new, text); new += 1
                case "-": add(.removed, old, text); old += 1
                case " ", nil: add(.same, new, text); old += 1; new += 1
                case "\\": break // "No newline at end of file"
                default: return nil
                }
            }
            next = new
        }
        guard added + removed > 0 else { return nil }
    }

    /// From texts that took each other's place somewhere in the file, so without numbers.
    init?(replacing parts: [(old: String, new: String)]) {
        func lines(_ text: String) -> [Substring] {
            let lines = text.fileLines
            return lines.last?.isEmpty == true ? lines.dropLast() : lines
        }
        for part in parts {
            if !self.lines.isEmpty { add(.gap) }
            let old = lines(part.old), new = lines(part.new)
            var gone = Set<Int>(), came = Set<Int>(), from = 0, to = 0
            for change in new.difference(from: old) {
                switch change {
                case .remove(let index, _, _): gone.insert(index)
                case .insert(let index, _, _): came.insert(index)
                }
            }
            while from < old.count || to < new.count {
                if gone.contains(from) {
                    add(.removed, 0, String(old[from]))
                    from += 1
                } else if came.contains(to) {
                    add(.added, 0, String(new[to]))
                    to += 1
                } else {
                    add(.same, 0, String(new[to]))
                    (from, to) = (from + 1, to + 1)
                }
            }
        }
        guard added + removed > 0 else { return nil }
    }

    /// Claude's `structuredPatch`.
    init?(patch: [[String: Any]]) {
        var hunks: [Hunk] = []
        for part in patch {
            guard let old = part["oldStart"] as? Int, let new = part["newStart"] as? Int, let lines = part["lines"] as? [String] else { return nil }
            hunks.append((old, new, lines.map { $0.last == "\r" ? $0.dropLast() : $0[...] }))
        }
        self.init(hunks: hunks)
    }

    /// Codex's unified diff. The lengths in a header say where its lines end:
    /// after them, Codex writes "Moved to: …" for a renamed file.
    init?(unified text: String) {
        let lines = text.fileLines
        var hunks: [Hunk] = [], index = 0
        while index < lines.count {
            guard let header = lines[index].prefixMatch(of: #/@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@/#),
                  let old = Int(header.1), let new = Int(header.3) else { index += 1; continue }
            var left = (old: header.2.flatMap { Int($0) } ?? 1, new: header.4.flatMap { Int($0) } ?? 1), body: [Substring] = []
            index += 1
            while left.old > 0 || left.new > 0 {
                guard index < lines.count else { return nil }
                switch lines[index].first {
                case "+": left.new -= 1
                case "-": left.old -= 1
                case "\\": break
                default: left.old -= 1; left.new -= 1
                }
                body.append(lines[index])
                index += 1
            }
            hunks.append((old, new, body))
        }
        self.init(hunks: hunks)
    }
}

private extension String {
    /// Swift takes "\r\n" as one character, so a split at "\n" alone would miss it.
    var fileLines: [Substring] { split(omittingEmptySubsequences: false) { $0 == "\n" || $0 == "\r\n" } }
}

extension FileEdit {
    /// What Claude's edit tools are about to do; the diff follows with the result.
    static func claude(_ tool: String, _ input: [String: Any]) -> FileEdit? {
        guard ["Edit", "MultiEdit", "Write", "NotebookEdit"].contains(tool) else { return nil }
        return (input["file_path"] ?? input["notebook_path"]).flatMap { $0 as? String }.map { FileEdit(path: $0) }
    }

    /// From the result that Claude Code keeps for itself.
    static func claudeDiff(_ result: [String: Any]) -> FileDiff? {
        if result["type"] as? String == "create", let content = result["content"] as? String { return FileDiff(content: content, .added) }
        return (result["structuredPatch"] as? [[String: Any]]).flatMap(FileDiff.init(patch:))
    }

    /// From the call itself. Nil where it does not say what was there before.
    static func claudeDiff(_ tool: String, _ input: [String: Any], created: Bool) -> FileDiff? {
        func part(_ edit: [String: Any]) -> (old: String, new: String)? {
            guard let old = edit["old_string"] as? String, let new = edit["new_string"] as? String else { return nil }
            return (old, new)
        }
        switch tool {
        case "Edit": return part(input).flatMap { FileDiff(replacing: [$0]) }
        case "MultiEdit": return FileDiff(replacing: (input["edits"] as? [[String: Any]] ?? []).compactMap(part))
        case "Write" where created: return (input["content"] as? String).flatMap { FileDiff(content: $0, .added) }
        default: return nil
        }
    }

    /// The files that changed while a command of Claude ran. Claude Code shows
    /// the lines of only a few of them.
    static func claudeShell(_ result: [String: Any]) -> [FileEdit] {
        guard let changes = result["bashEditDiff"] as? [String: Any] else { return [] }
        func paths(_ key: String) -> [String] { changes[key] as? [String] ?? [] }
        var edits: [FileEdit] = [], places: [String: Int] = [:]
        func place(_ path: String) -> Int {
            if let index = places[path] { return index }
            edits.append(FileEdit(path: path))
            places[path] = edits.count - 1
            return edits.count - 1
        }
        let changed = paths("changedFiles"), counts = changes["changedLines"] as? [Any] ?? []
        for (index, path) in changed.enumerated() {
            let edit = place(path)
            // A file that is not text has none.
            guard counts.count == changed.count, let count = counts[index] as? [String: Any],
                  let added = count["added"] as? Int, let removed = count["removed"] as? Int, added + removed > 0 else { continue }
            edits[edit].counts = LineCount(added: added, removed: removed)
        }
        for file in changes["files"] as? [[String: Any]] ?? [] {
            guard let path = file["filePath"] as? String else { continue }
            let edit = place(path)
            edits[edit].diff = (file["hunks"] as? [[String: Any]]).flatMap(FileDiff.init(patch:))
            edits[edit].created = file["created"] as? Bool == true
            edits[edit].deleted = file["deleted"] as? Bool == true
        }
        for path in paths("createdFiles") { edits[place(path)].created = true }
        for path in paths("deletedFiles") { edits[place(path)].deleted = true }
        return edits
    }

    static func codex(_ change: [String: Any], done: Bool) -> FileEdit? {
        guard let path = change["path"] as? String else { return nil }
        let kind = change["kind"] as? [String: Any], type = kind?["type"] as? String
        var edit = FileEdit(path: path, movedTo: kind?["move_path"] as? String, deleted: type == "delete", created: done && type == "add")
        if done, let text = change["diff"] as? String {
            edit.diff = switch type {
            case "add": FileDiff(content: text, .added)
            case "delete": FileDiff(content: text, .removed)
            default: FileDiff(unified: text)
            }
        }
        return edit
    }
}

extension String {
    /// A path as it reads best in a chat about `folder`.
    func path(in folder: String) -> String {
        // The agents write /private/tmp for /tmp, and the system only shortens that for files that exist.
        func plain(_ path: String) -> String {
            ["/private/tmp/", "/private/var/"].contains { path.hasPrefix($0) } ? String(path.dropFirst(8)) : path
        }
        let full = hasPrefix("/") || hasPrefix("~") ? self : (folder as NSString).appendingPathComponent(self)
        let path = plain((full as NSString).standardizingPath), folder = plain((folder as NSString).standardizingPath)
        if path == folder { return "." }
        return path.hasPrefix(folder + "/") ? String(path.dropFirst(folder.count + 1)) : (path as NSString).abbreviatingWithTildeInPath
    }
}

// MARK: Commands

extension ToolActivity {
    static func shell(_ command: String, in folder: String? = nil) -> ToolActivity {
        let command = Shell.unwrapped(command)
        let looks = Shell.looks(command)?.map { look in
            // Codex names files from the folder of the command.
            guard let folder, look.kind != .searched, !look.name.hasPrefix("/"), !look.name.hasPrefix("~") else { return look }
            return Look(kind: look.kind, name: (folder as NSString).appendingPathComponent(look.name))
        }
        return looks.map(ToolActivity.looks) ?? .command(command)
    }

    /// For a tool with a name of its own.
    static func tool(_ name: String, _ input: [String: Any]) -> ToolActivity? {
        func text(_ key: String) -> String? { input[key] as? String }
        // "mcp__lean-ctx__ctx_read" from Claude, "lean-ctx:ctx_read" from Codex.
        let own = name.contains("lean-ctx") ? name.components(separatedBy: name.contains(":") ? ":" : "__").last ?? name : name
        let isLeanContext = own != name
        if let edit = FileEdit.claude(name, input) { return .edits([edit]) }
        switch own {
        case "Bash": return text("command").map { shell($0) }
        case "ctx_shell" where isLeanContext: return text("command").map { shell($0, in: text("cwd")) }
        case "Read": return text("file_path").map { .looks([Look(kind: .read, name: $0)]) }
        case "Grep", "Glob": return text("pattern").map { .looks([Look(kind: .searched, name: $0)]) }
        case "LS": return text("path").map { .looks([Look(kind: .listed, name: $0)]) }
        case "ctx_read" where isLeanContext: return text("path").map { .looks([Look(kind: .read, name: $0)]) }
        case "ctx_multi_read" where isLeanContext:
            return (input["paths"] as? [String]).flatMap { $0.isEmpty ? nil : .looks($0.map { Look(kind: .read, name: $0) }) }
        case "ctx_search" where isLeanContext: return text("pattern").map { .looks([Look(kind: .searched, name: $0)]) }
        case "ctx_tree" where isLeanContext: return .looks([Look(kind: .listed, name: text("path") ?? ".")])
        default: return nil
        }
    }

    /// lean-ctx's shell does not report a failure. Agents often print the code
    /// themselves, as the last line: "---EXIT:3".
    static func saysFailed(_ output: String) -> Bool {
        let last = output.split(whereSeparator: \.isNewline).last { !$0.allSatisfy(\.isWhitespace) }
        return last?.wholeMatch(of: #/\W*EXIT:\s*-?0*[1-9]\d*\s*/#) != nil
    }

    /// The end of a long output, and how many lines come before it.
    static func tail(_ output: String, lines count: Int = 20) -> (text: Substring, earlier: Int) {
        var text = output[...]
        while text.last?.isNewline == true { text.removeLast() }
        let breaks = text.indices.filter { text[$0].isNewline }
        guard breaks.count >= count else { return (text, 0) }
        return (text[text.index(after: breaks[breaks.count - count])...], breaks.count - count + 1)
    }
}

/// A file read, a search or a folder listing.
struct Look: Hashable {
    enum Kind: String { case read = "Read", searched = "Searched", listed = "Listed" }
    let kind: Kind
    /// A path, or the pattern of a search.
    let name: String

    /// Each file, pattern and folder once, with paths from the project folder.
    static func distinct(_ looks: [Look], in folder: String) -> [Look] {
        var seen = Set<Look>()
        return looks.map { $0.kind == .searched ? $0 : Look(kind: $0.kind, name: $0.name.path(in: folder)) }.filter { seen.insert($0).inserted }
    }

    /// "Read 3 files, searched 2 patterns", for distinct ones.
    static func summary(_ looks: [Look]) -> String {
        let parts = [(Kind.read, "file"), (.searched, "pattern"), (.listed, "folder")].compactMap { kind, noun -> String? in
            let count = looks.count { $0.kind == kind }
            return count == 0 ? nil : "\(kind.rawValue.lowercased()) \(count) \(noun)\(count == 1 ? "" : "s")"
        }
        let text = parts.joined(separator: ", ")
        return text.prefix(1).uppercased() + text.dropFirst()
    }
}

/// Finds commands that only read. Not a shell: whatever it is unsure about,
/// such as a variable or a redirect, makes it give up.
enum Shell {
    private struct Word {
        var text = ""
        /// Has a pattern that the shell replaces by file names.
        var glob = false
    }
    private struct Part {
        var words: [Word] = []
        /// Takes the output of the part before it.
        var piped = false
    }

    /// The script in `/bin/zsh -lc '…'`, as Codex runs every command.
    static func unwrapped(_ command: String) -> String {
        guard let parts = parse(command), parts.count == 1, parts[0].words.count == 3 else { return command }
        let words = parts[0].words.map(\.text)
        return ["zsh", "bash", "sh"].contains((words[0] as NSString).lastPathComponent) && ["-c", "-lc"].contains(words[1]) ? words[2] : command
    }

    /// Nil unless every part of the command only reads, searches or lists.
    static func looks(_ command: String, depth: Int = 0) -> [Look]? {
        guard depth < 4, let parts = parse(command) else { return nil }
        var all: [Look] = []
        for part in parts {
            guard let found = looks(part, depth: depth), !found.isEmpty || part.piped else { return nil }
            all += found
        }
        return all.isEmpty ? nil : all
    }

    private static func looks(_ part: Part, depth: Int) -> [Look]? {
        guard let first = part.words.first, !first.glob else { return nil }
        let words = Array(part.words.dropFirst())
        func named(_ kind: Look.Kind, _ words: [Word]) -> [Look]? {
            // How many files a pattern stands for is not known.
            words.contains(where: \.glob) ? nil : words.filter { $0.text != "-" }.map { Look(kind: kind, name: $0.text) }
        }
        switch first.text {
        case "cat":
            return named(.read, operands(words, valued: []).rest)
        case "head", "tail":
            return named(.read, operands(words, valued: ["-n", "-c", "--lines", "--bytes"]).rest)
        case "sed":
            // Other scripts can write files or run commands.
            guard words.count >= 2, words[0].text == "-n", !words[1].glob,
                  words[1].text.wholeMatch(of: #/\s*(\d+|\$)(,(\d+|\$))?p(\s*;\s*(\d+|\$)(,(\d+|\$))?p)*\s*;?\s*/#) != nil,
                  !words.dropFirst(2).contains(where: { $0.text.hasPrefix("-") }) else { return nil }
            return named(.read, Array(words.dropFirst(2)))
        case "ls":
            let folders = operands(words, valued: ["-I"]).rest
            return named(.listed, folders.isEmpty ? [Word(text: ".")] : folders)
        case "find":
            return find(words)
        case "rg", "grep":
            return search(words, ripgrep: first.text == "rg")
        case let name where (name as NSString).lastPathComponent == "lean-ctx":
            return leanContext(words, depth: depth)
        default:
            return nil
        }
    }

    /// Splits off options. `valued` ones take the next word.
    private static func operands(_ words: [Word], valued: Set<String>) -> (options: [(name: String, value: String?)], rest: [Word]) {
        var options: [(name: String, value: String?)] = [], rest: [Word] = [], index = 0
        while index < words.count {
            let text = words[index].text
            index += 1
            if text == "--" { rest += words[index...]; break }
            guard text.hasPrefix("-"), text != "-" else { rest.append(words[index - 1]); continue }
            if valued.contains(text), index < words.count {
                options.append((text, words[index].text))
                index += 1
            } else if let last = text.last, text.wholeMatch(of: #/-[A-Za-z]{2,}/#) != nil, valued.contains("-\(last)"), index < words.count {
                options += [(text, nil), ("-\(last)", words[index].text)] // Such as "-rne".
                index += 1
            } else {
                options.append((text, nil))
            }
        }
        return (options, rest)
    }

    private static func search(_ words: [Word], ripgrep: Bool) -> [Look]? {
        let shared: Set = ["-e", "--regexp", "-A", "-B", "-C", "-m", "--max-count", "--after-context", "--before-context", "--context", "--color"]
        let own: Set = ripgrep
            ? ["-g", "--glob", "--iglob", "-t", "--type", "-T", "--type-not", "-d", "--max-depth", "-M", "--max-columns", "-j", "--threads", "--sort", "--sortr", "-r", "--replace", "-E", "--encoding"]
            : ["--include", "--exclude", "--exclude-dir", "-d", "-D"]
        let (options, rest) = operands(words, valued: shared.union(own))
        // These run a program, or take their patterns from a file.
        guard !options.contains(where: { option in
            ["--pre", "--hostname-bin", "--file"].contains { option.name.hasPrefix($0) && option.name != "--files" && !option.name.hasPrefix("--files-") }
                || option.name.wholeMatch(of: #/-[abchHiIlLnNoqsSuUvwxz0-9]*f.*/#) != nil
        }) else { return nil }
        if ripgrep, options.contains(where: { $0.name == "--files" }) {
            guard !rest.contains(where: \.glob) else { return nil }
            return (rest.isEmpty ? ["."] : rest.map(\.text)).map { Look(kind: .listed, name: $0) }
        }
        var patterns = options.filter { ["-e", "--regexp"].contains($0.name) }.compactMap(\.value)
        patterns += options.compactMap { $0.name.hasPrefix("--regexp=") ? String($0.name.dropFirst(9)) : nil }
        if patterns.isEmpty {
            guard let first = rest.first, !first.glob else { return nil }
            patterns = [first.text]
        }
        return patterns.map { Look(kind: .searched, name: $0) }
    }

    private static func find(_ words: [Word]) -> [Look]? {
        let actions = ["-exec", "-ok", "-delete", "-fprint", "-fls", "-files0"]
        guard !words.contains(where: { word in word.glob || actions.contains { word.text.hasPrefix($0) } }) else { return nil }
        let names: Set = ["-name", "-iname", "-path", "-ipath", "-wholename", "-regex", "-iregex"]
        let patterns = words.indices.dropLast().filter { names.contains(words[$0].text) }.map { words[$0 + 1].text }
        if !patterns.isEmpty { return patterns.map { Look(kind: .searched, name: $0) } }
        let folders = words.drop { ["-H", "-L", "-P", "-E", "-X", "-x", "-s"].contains($0.text) }
            .prefix { !$0.text.hasPrefix("-") && !["(", "!"].contains($0.text) }.map(\.text)
        return (folders.isEmpty ? ["."] : folders).map { Look(kind: .listed, name: $0) }
    }

    private static func leanContext(_ words: [Word], depth: Int) -> [Look]? {
        guard let verb = words.first?.text, !words.contains(where: \.glob) else { return nil }
        let rest = Array(words.dropFirst())
        switch verb {
        case "-c", "-t", "exec":
            let script = rest.first?.text == "--raw" ? Array(rest.dropFirst()) : rest
            // Several words are not joined here, because their quotes are gone.
            return script.count == 1 ? looks(script[0].text, depth: depth + 1) : nil
        case "read":
            let files = operands(rest, valued: ["-m", "--mode"]).rest
            return files.isEmpty ? nil : files.map { Look(kind: .read, name: $0.text) }
        case "grep", "find":
            return operands(rest, valued: []).rest.first.map { [Look(kind: .searched, name: $0.text)] }
        case "ls":
            let folders = operands(rest, valued: []).rest.map(\.text)
            return (folders.isEmpty ? ["."] : folders).map { Look(kind: .listed, name: $0) }
        default:
            return nil
        }
    }

    /// The simple commands of a line. Nil for anything but words, quotes and
    /// `;`, `&&`, `||` and `|`.
    private static func parse(_ command: String) -> [Part]? {
        var parts: [Part] = [], part = Part(), word: Word?
        let text = Array(command.replacingOccurrences(of: "\r\n", with: "\n").trimmingCharacters(in: .whitespacesAndNewlines))
        var index = 0
        func peek() -> Character? { index < text.count ? text[index] : nil }
        /// "$" stands for itself only before these.
        func isPlainDollar() -> Bool { peek().map { [" ", "\"", "|", ")", "/", "\n"].contains($0) } ?? true }
        func endWord() {
            if let done = word { part.words.append(done) }
            word = nil
        }
        func endPart(pipe: Bool) -> Bool {
            endWord()
            guard !part.words.isEmpty else { return false }
            parts.append(part)
            part = Part(piped: pipe)
            return true
        }
        while let character = peek() {
            index += 1
            switch character {
            case " ", "\t":
                endWord()
            case "\n":
                endWord()
                if !part.words.isEmpty, !endPart(pipe: false) { return nil }
            case ";":
                guard peek() != ";", endPart(pipe: false) else { return nil }
            case "&":
                guard peek() == "&", endPart(pipe: false) else { return nil }
                index += 1
            case "|":
                guard peek() != "&" else { return nil }
                let both = peek() == "|"
                if both { index += 1 }
                guard endPart(pipe: !both) else { return nil }
            case "'":
                guard let end = text[index...].firstIndex(of: "'") else { return nil }
                word = Word(text: (word?.text ?? "") + String(text[index..<end]), glob: word?.glob ?? false)
                index = end + 1
            case "\"":
                var quoted = word ?? Word(), closed = false
                while let next = peek() {
                    index += 1
                    if next == "\"" { closed = true; break }
                    if next == "`" || next == "$" && !isPlainDollar() { return nil }
                    if next == "\\", let escaped = peek(), ["\"", "\\", "$", "`", "\n"].contains(escaped) {
                        index += 1
                        if escaped != "\n" { quoted.text.append(escaped) }
                    } else {
                        quoted.text.append(next)
                    }
                }
                guard closed else { return nil }
                word = quoted
            case "\\":
                guard let escaped = peek() else { return nil }
                index += 1
                if escaped != "\n" { word = Word(text: (word?.text ?? "") + String(escaped), glob: word?.glob ?? false) }
            case "<", ">", "(", ")", "{", "}", "`":
                return nil
            case "$" where !isPlainDollar():
                return nil
            case "#" where word == nil:
                return nil
            default:
                var longer = word ?? Word()
                longer.text.append(character)
                if ["*", "?", "["].contains(character) { longer.glob = true }
                word = longer
            }
        }
        endWord()
        if !part.words.isEmpty { parts.append(part) } else if part.piped { return nil }
        return parts.isEmpty ? nil : parts
    }
}

// MARK: The chat

extension ChatItem {
    /// "Finished in 1m 12s".
    static func finished(milliseconds: Int) -> ChatItem {
        ChatItem(kind: .time, text: "Finished in \(duration(milliseconds: milliseconds))")
    }

    static func duration(milliseconds: Int) -> String {
        let seconds = max(1, Int((Double(milliseconds) / 1000).rounded()))
        if seconds < 60 { return "\(seconds)s" }
        return seconds < 3600 ? "\(seconds / 60)m \(seconds % 60)s" : "\(seconds / 3600)h \(seconds % 3600 / 60)m"
    }
}

extension ChatRow {
    /// A tool call other than an edit. It is listed in the side panel, not in the chat.
    var isTask: Bool {
        guard items[0].kind == .tool else { return false }
        if case .edits = items[0].activity { return false }
        return true
    }
}

extension [ChatItem] {
    /// The files of the running tools, for verbose mode. Between tools, the one
    /// touched last, as a read is over too fast to be seen.
    func workingFiles(in folder: String) -> [String] {
        func files(_ item: ChatItem) -> [String] {
            switch item.activity {
            case .edits(let edits): edits.map { $0.movedTo ?? $0.path }
            case .looks(let looks): looks.filter { $0.kind == .read }.map(\.name)
            default: []
            }
        }
        let tools = filter { $0.kind == .tool }, running = tools.filter { $0.state == .running }
        let shown = running.isEmpty ? tools.last { $0.state == .done && !files($0).isEmpty }.map(files) ?? [] : running.flatMap(files)
        var seen = Set<String>()
        return shown.map { $0.path(in: folder) }.filter { seen.insert($0).inserted }
    }

    /// Tools that will get no result any more.
    mutating func stopTools() {
        for index in indices where self[index].kind == .tool && self[index].state == .running { self[index].state = .stopped }
    }

    /// Below the answer, but above messages that were sent meanwhile and wait.
    mutating func addTime(milliseconds: Int?) {
        guard let milliseconds else { return }
        let answer = lastIndex { $0.kind != .user }.flatMap { self[$0].kind == .time ? nil : $0 + 1 }
        insert(.finished(milliseconds: milliseconds), at: answer ?? count)
    }
}

/// A row of the chat: an item, or reads and searches that follow each other.
struct ChatRow: Identifiable {
    private(set) var items: [ChatItem]
    private(set) var looks: [Look] = []
    /// Of the first item, so it stays while the row grows.
    var id: UUID { items[0].id }
    var running: Bool { items.contains { $0.state == .running } }

    static func rows(_ items: [ChatItem]) -> [ChatRow] {
        var rows: [ChatRow] = []
        for item in items {
            // An answer begins empty; a tool may still come first.
            if item.kind == .assistant, item.text.isEmpty { continue }
            guard case .looks(let looks) = item.activity, item.state == .running || item.state == .done else {
                rows.append(ChatRow(items: [item]))
                continue
            }
            if let last = rows.indices.last, !rows[last].looks.isEmpty {
                rows[last].items.append(item)
                rows[last].looks += looks
            } else {
                rows.append(ChatRow(items: [item], looks: looks))
            }
        }
        return rows
    }
}
