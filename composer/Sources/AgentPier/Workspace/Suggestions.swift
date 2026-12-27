import SwiftUI
import AppKit

/// A slash command (Claude) or skill (Codex) offered while typing.
struct Suggestion: Identifiable, Equatable {
    let name: String
    let detail: String
    var id: String { name }
}

@MainActor
enum SuggestionCatalog {
    private static var cache: [String: [Suggestion]] = [:]

    /// ponytail: cached until the app quits; new skills show after a relaunch.
    static func load(agent: AgentID, directory: String) async -> [Suggestion] {
        guard agent.isConfigured else { return [] }
        let key = agent.rawValue + "\n" + directory
        if let cached = cache[key] { return cached }
        let found: [Suggestion]
        if agent.provider == .claude {
            let binary = ExecutableLocator.find("claude") ?? "claude"
            let words = agent.executablePrefix.dropLast() + [SessionLauncher.quote(binary)]
            found = await Task.detached { claude(words.joined(separator: " "), directory: directory) }.value
        } else {
            let home = agent.codexHome
            found = await Task.detached { codex(home: home, directory: directory) }.value
        }
        if !found.isEmpty { cache[key] = found }
        return found
    }

    /// The `initialize` reply lists every command, skill and plugin command
    /// Claude accepts in this project. No model call is made.
    private nonisolated static func claude(_ command: String, directory: String) -> [Suggestion] {
        let process = Process(), input = Pipe(), output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", "exec \(command) -p --input-format stream-json --output-format stream-json --verbose"]
        process.currentDirectoryURL = URL(fileURLWithPath: directory)
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        guard (try? process.run()) != nil else { return [] }
        let timeout = DispatchWorkItem { process.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + 30, execute: timeout)
        defer { timeout.cancel(); process.terminate() }

        let request = #"{"type":"control_request","request_id":"1","request":{"subtype":"initialize"}}"# + "\n"
        try? input.fileHandleForWriting.write(contentsOf: Data(request.utf8))
        var buffer = Data()
        while case let data = output.fileHandleForReading.availableData, !data.isEmpty {
            buffer.append(data)
            while let newline = buffer.firstIndex(of: 0x0A) {
                let line = buffer[buffer.startIndex..<newline]
                if let message = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                   message["type"] as? String == "control_response",
                   let response = (message["response"] as? [String: Any])?["response"] as? [String: Any] {
                    return (response["commands"] as? [[String: Any]] ?? []).compactMap { entry in
                        (entry["name"] as? String).map {
                            Suggestion(name: "/" + $0, detail: entry["description"] as? String ?? "")
                        }
                    }
                }
                buffer.removeSubrange(buffer.startIndex...newline)
            }
        }
        return []
    }

    /// `codex app-server` runs no slash commands; skills are mentioned as `$name`.
    private nonisolated static func codex(home: URL, directory: String) -> [Suggestion] {
        let files = FileManager.default
        let roots = [URL(fileURLWithPath: directory).appendingPathComponent(".agents/skills"),
                     home.appendingPathComponent("skills"),
                     files.homeDirectoryForCurrentUser.appendingPathComponent(".agents/skills")]
        var seen: [String: Suggestion] = [:]
        for root in roots {
            for folder in (try? files.contentsOfDirectory(atPath: root.path)) ?? [] {
                let file = root.appendingPathComponent(folder).appendingPathComponent("SKILL.md")
                guard let text = try? String(contentsOf: file, encoding: .utf8) else { continue }
                // ponytail: reads single-line front matter only, not YAML blocks.
                let detail = text.split(separator: "\n").first { $0.hasPrefix("description:") }
                    .map { $0.dropFirst(12).trimmingCharacters(in: CharacterSet(charactersIn: " \"'>|")) }
                let name = "$" + folder
                if seen[name] == nil { seen[name] = Suggestion(name: name, detail: detail ?? "") }
            }
        }
        return seen.values.sorted { $0.name < $1.name }
    }

    /// Matches while the text is a single word starting with "/" (or "$").
    /// Names that start with the query come first.
    static func matches(_ text: String, in all: [Suggestion]) -> [Suggestion] {
        guard let first = text.first, first == "/" || first == "$",
              !text.contains(where: \.isWhitespace) else { return [] }
        let query = text.dropFirst().lowercased()
        if query.isEmpty { return all }
        let hits = all.filter { $0.name.dropFirst().lowercased().contains(query) }
        let leading = hits.filter { $0.name.dropFirst().lowercased().hasPrefix(query) }
        return leading + hits.filter { !leading.contains($0) }
    }
}

/// The menu for `text`: ↑↓ choose, Return or Tab insert, Esc closes.
struct SuggestionMenu: View {
    @Binding var text: String
    let agent: AgentID
    let directory: String?
    let focused: Bool
    /// The most the list may take.
    var maxHeight: CGFloat = .infinity

    @State private var all: [Suggestion] = []
    @State private var selected = 0
    @State private var dismissed: String?
    @State private var monitor: Any?

    private var matches: [Suggestion] {
        focused && text != dismissed ? SuggestionCatalog.matches(text, in: all) : []
    }

    var body: some View {
        let items = matches
        VStack(spacing: 0) {
            if !items.isEmpty { list(items) }
        }
        .task(id: agent.rawValue + (directory ?? "")) {
            all = []
            all = await SuggestionCatalog.load(
                agent: agent, directory: directory ?? FileManager.default.homeDirectoryForCurrentUser.path)
        }
        .onChange(of: text) { selected = 0 }
        .onChange(of: items.isEmpty, initial: true) { _, empty in watchKeys(!empty) }
        .onDisappear { watchKeys(false) }
    }

    private func list(_ items: [Suggestion]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        Button { accept(item) } label: {
                            HStack(spacing: Theme.Space.sm) {
                                Text(item.name).font(Theme.Typeface.path)
                                    .foregroundStyle(Theme.Palette.textPrimary)
                                    .layoutPriority(1)
                                Text(item.detail).font(Theme.Typeface.secondary)
                                    .foregroundStyle(Theme.Palette.textSecondary)
                                Spacer(minLength: 0)
                            }
                            .lineLimit(1)
                            .padding(.horizontal, Theme.Space.sm)
                            .frame(height: 28.zoomed)
                            .background(index == selected ? Theme.Palette.selection : .clear,
                                        in: RoundedRectangle(cornerRadius: Theme.Radius.control))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(item.detail)
                        .id(item.id)
                    }
                }
                .padding(4.zoomed)
            }
            .frame(height: min((CGFloat(items.count) * 28 + 8).zoomed, 232.zoomed, maxHeight))
            .onChange(of: selected) {
                if items.indices.contains(selected) { proxy.scrollTo(items[selected].id) }
            }
        }
        .background(Theme.Palette.elevated, in: RoundedRectangle(cornerRadius: Theme.Radius.popover))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.popover).stroke(Theme.Palette.border))
    }

    private func accept(_ item: Suggestion) {
        text = item.name + " "
    }

    /// A local monitor sees the keys before the text field does, so one
    /// implementation serves both the chat field and the prompt editor.
    private func watchKeys(_ on: Bool) {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        guard on else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let items = matches
            // Leave modified keys alone (⌘↩ still starts the session).
            guard !items.isEmpty, !(event.window is PalettePanel),
                  event.modifierFlags.isDisjoint(with: [.command, .option, .control, .shift])
            else { return event }
            let current = min(selected, items.count - 1)
            switch event.keyCode {
            case 126: selected = (current + items.count - 1) % items.count
            case 125: selected = (current + 1) % items.count
            case 36, 48, 76: accept(items[current])
            case 53: dismissed = text
            default: return event
            }
            return nil
        }
    }
}
