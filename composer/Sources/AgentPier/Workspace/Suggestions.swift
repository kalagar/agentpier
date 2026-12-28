import SwiftUI
import AppKit

/// A slash command (Claude) or skill (Codex) offered while typing.
struct Suggestion: Identifiable, Equatable {
    let name: String
    let detail: String
    /// `name` is a path in the project.
    var isFile = false
    /// From Codex, for the message.
    var skill: Skill?
    /// Where the skill is, if another one has the same name.
    var place: String?
    var id: String { name + (skill?.path ?? "") }
}

@MainActor
enum SuggestionCatalog {
    private static var cache: [String: (items: [Suggestion], read: Date)] = [:]
    /// Tabs of the same account and project share one question.
    private static var questions: [String: Task<[Suggestion], Never>] = [:]

    private static func key(_ agent: AgentID, _ directory: String, _ inLauncher: Bool) -> String {
        [agent.rawValue, directory, inLauncher ? "launcher" : ""].joined(separator: "\n")
    }

    /// The last list, however old, to show while `load` reads a new one.
    static func known(agent: AgentID, directory: String, inLauncher: Bool) -> [Suggestion]? {
        cache[key(agent, directory, inLauncher)]?.items
    }

    /// A list older than a few seconds is read again, so new skills show without
    /// a relaunch. If that gets no answer, the last list stays.
    /// `inLauncher`: the launcher passes on plain text, and lists the folders itself.
    static func load(agent: AgentID, directory: String, inLauncher: Bool) async -> [Suggestion] {
        guard agent.isConfigured else { return [] }
        let key = key(agent, directory, inLauncher)
        if let cached = cache[key], -cached.read.timeIntervalSinceNow < 10 { return cached.items }
        if let running = questions[key] { return await running.value }
        let question = Task { () -> [Suggestion] in
            var found: [Suggestion]
            if agent.provider == .claude {
                found = await Task.detached { claude(agent, directory: directory) }.value
            } else if !inLauncher {
                found = await askCodex(agent, in: directory)
            } else {
                let home = agent.codexHome
                found = await Task.detached { codex(home: home, directory: directory) }.value
            }
            let answered = !found.isEmpty
            if answered { cache[key] = (found, Date()) }
            return answered ? found : cache[key]?.items ?? found
        }
        questions[key] = question
        let found = await question.value
        questions[key] = nil
        return found
    }

    static let mcpCommand = Suggestion(name: "/mcp", detail: "See and control MCP servers")
    static func isMcpCommand(_ text: String) -> Bool { text.trimmingCharacters(in: .whitespacesAndNewlines) == mcpCommand.name }

    /// The `initialize` reply lists every command, skill and plugin command
    /// Claude accepts in this project. No model call is made.
    private nonisolated static func claude(_ agent: AgentID, directory: String) -> [Suggestion] {
        let reply = ClaudeHandshake.run(agent, directory: directory, timeout: 30)
        return (reply?["commands"] as? [[String: Any]] ?? []).compactMap { entry in
            (entry["name"] as? String).map {
                Suggestion(name: "/" + $0, detail: entry["description"] as? String ?? "")
            }
        }
    }

    /// The skills that Codex itself finds for the account and the folder. This
    /// needs no conversation and starts no turn. Empty if it does not answer.
    private static func askCodex(_ agent: AgentID, in directory: String) async -> [Suggestion] {
        let environment = agent.processEnvironment
        return await Task.detached { () -> [Suggestion] in
            guard let codex = ExecutableLocator.find("codex") else { return [] }
            // Without folders, Codex takes the one that it runs in.
            let reply = try? AppServerSession.run(codexPath: codex, environment: environment, directory: directory, timeout: 20) { call in
                try call("skills/list", [:])
            }
            return skills(in: reply ?? [:])
        }.value
    }

    nonisolated static func skills(in reply: [String: Any]) -> [Suggestion] {
        let entries = (reply["data"] as? [[String: Any]] ?? []).flatMap { $0["skills"] as? [[String: Any]] ?? [] }
        let found = entries.compactMap { entry -> Suggestion? in
            guard entry["enabled"] as? Bool != false, let name = entry["name"] as? String, !name.isEmpty,
                  let path = entry["path"] as? String, !path.isEmpty else { return nil }
            return Suggestion(name: "$" + name, detail: entry["description"] as? String ?? "", skill: Skill(name: name, path: path))
        }
        let sameName = Dictionary(grouping: found, by: \.name)
        return found.map { item in
            var item = item
            if sameName[item.name]!.count > 1 { item.place = item.skill.map { ($0.path as NSString).abbreviatingWithTildeInPath } }
            return item
        }.sorted { ($0.name, $0.id) < ($1.name, $1.id) }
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

    /// What to look for while the text is a single word starting with "/" (or "$").
    static func query(in text: String) -> String? {
        guard let first = text.first, first == "/" || first == "$", !text.contains(where: \.isWhitespace) else { return nil }
        return text.dropFirst().lowercased()
    }

    /// Names that start with the query come first.
    static func matches(_ text: String, in all: [Suggestion]) -> [Suggestion] {
        guard let query = query(in: text) else { return [] }
        // `$` is for Codex's skills only.
        let all = text.hasPrefix("$") ? all.filter { $0 != mcpCommand } : all
        if query.isEmpty { return all }
        let hits = all.filter { $0.name.dropFirst().lowercased().contains(query) }
        let leading = hits.filter { $0.name.dropFirst().lowercased().hasPrefix(query) }
        return leading + hits.filter { !leading.contains($0) }
    }
}

/// The menu for `text`, or for the `@` at the cursor: ↑↓ choose, Return or Tab insert, Esc closes.
struct SuggestionMenu: View {
    @Binding var text: String
    let agent: AgentID
    let directory: String?
    let focused: Bool
    /// The most the list may take.
    var maxHeight: CGFloat = .infinity
    /// Nil where files cannot be mentioned.
    var link: EditorLink?
    /// Takes the chosen skill. Nil in the launcher, which sends only text.
    var skill: Binding<Skill?>?

    @State private var files: [Suggestion] = []
    /// The commands or skills, and the account and folder that they belong to.
    @State private var loaded: (place: String, items: [Suggestion])?
    /// Of the rows, where some are higher.
    @State private var rowsHeight: CGFloat = 0
    @State private var selected = 0
    @State private var dismissed: String?
    @State private var monitor: Any?

    private var mention: Mention? {
        focused ? link?.cursor.flatMap { Mention(in: text, cursor: $0) } : nil
    }

    private var place: String { agent.rawValue + "\n" + (directory ?? "") }
    private var all: [Suggestion] {
        let listed = loaded.flatMap { $0.place == place ? $0.items : nil } ?? []
        // AgentPier's own, which opens the MCP tab. The launcher starts the CLI, which has its own.
        guard skill != nil, agent.provider != .copilot else { return listed }
        return [SuggestionCatalog.mcpCommand] + listed.filter { $0.name != SuggestionCatalog.mcpCommand.name }
    }
    /// A command or skill is being typed. Each time that starts, the list is checked again.
    private var querying: Bool { focused && SuggestionCatalog.query(in: text) != nil }
    /// Codex is asked by starting it, so not before its list is needed.
    private var needsList: Bool { skill == nil || agent.provider != .codex || querying }

    private func loadList() async {
        guard needsList else { return }
        let place = place, inLauncher = skill == nil
        let folder = directory ?? FileManager.default.homeDirectoryForCurrentUser.path
        if let known = SuggestionCatalog.known(agent: agent, directory: folder, inLauncher: inLauncher) { show(known, for: place) }
        let found = await SuggestionCatalog.load(agent: agent, directory: folder, inLauncher: inLauncher)
        guard !Task.isCancelled else { return }
        show(found, for: place)
    }

    /// A list that changes while open keeps the row that was selected.
    private func show(_ items: [Suggestion], for place: String) {
        guard loaded?.place != place || loaded?.items != items else { return }
        let current = matches.indices.contains(selected) ? matches[selected].id : nil
        loaded = (place, items)
        if let row = matches.firstIndex(where: { $0.id == current }) { selected = row } else { selectChosen() }
    }

    /// The first row, or the skill that the message already has: Return must not
    /// replace it with another one of the same name.
    private func selectChosen() {
        let chosen = skill?.wrappedValue
        selected = chosen.flatMap { chosen in matches.firstIndex { $0.skill == chosen } } ?? 0
    }

    private var matches: [Suggestion] {
        guard focused, text != dismissed else { return [] }
        return mention == nil ? SuggestionCatalog.matches(text, in: all) : files
    }

    private func findFiles() async {
        guard let query = mention?.query, let directory else { files = []; return }
        let found = await ProjectFiles.shared.matches(query, in: directory).map { Suggestion(name: $0, detail: "", isFile: true) }
        if mention?.query == query, files != found { (files, selected) = (found, 0) }
    }

    var body: some View {
        let items = matches
        VStack(spacing: 0) {
            if !items.isEmpty { list(items) }
        }
        .task(id: [place, "\(needsList)", "\(querying)"]) { await loadList() }
        .task(id: mention?.query) { await findFiles() }
        .task(id: mention != nil) {
            guard mention != nil, let directory else { return }
            await ProjectFiles.shared.refresh(directory)
            await findFiles()
        }
        .onChange(of: text) { selectChosen() }
        .onChange(of: items.isEmpty, initial: true) { _, empty in watchKeys(!empty) }
        .onDisappear { watchKeys(false) }
    }

    private func list(_ items: [Suggestion]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        Button { accept(item) } label: {
                            if item.isFile { fileRow(item, selected: index == selected) } else { commandRow(item, selected: index == selected) }
                        }
                        .buttonStyle(.plain)
                        .help(item.isFile ? item.name : item.detail)
                        .id(item.id)
                    }
                }
                .padding((items[0].isFile ? 6 : 4).zoomed)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { rowsHeight = $0 }
            }
            .frame(height: min(max((items[0].isFile ? CGFloat(items.count) * 34 + 10 : CGFloat(items.count) * 28 + 8).zoomed,
                                   items.contains { $0.place != nil } ? rowsHeight : 0), 232.zoomed, maxHeight))
            .onAppear { if selected > 0, items.indices.contains(selected) { proxy.scrollTo(items[selected].id) } }
            .onChange(of: selected) {
                if items.indices.contains(selected) { proxy.scrollTo(items[selected].id) }
            }
        }
        .background(items[0].isFile ? Theme.Palette.popoverBackground : Theme.Palette.elevated, in: shape(items[0]))
        .overlay(shape(items[0]).stroke(items[0].isFile ? Theme.Palette.borderStrong : Theme.Palette.border))
    }

    private func shape(_ item: Suggestion) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: item.isFile ? Theme.Radius.send : Theme.Radius.popover)
    }

    private func commandRow(_ item: Suggestion, selected: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Theme.Space.sm) {
                Text(item.name).font(Theme.Typeface.path)
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .layoutPriority(1)
                Text(item.detail).font(Theme.Typeface.secondary)
                    .foregroundStyle(Theme.Palette.textSecondary)
                Spacer(minLength: 0)
            }
            .lineLimit(1)
            .frame(height: 28.zoomed)
            if let place = item.place {
                // Never cut, because the difference can be anywhere in it.
                Text(place).font(Theme.Typeface.path)
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 6.zoomed)
            }
        }
        .padding(.horizontal, Theme.Space.sm)
        .background(selected ? Theme.Palette.selection : .clear, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
        .contentShape(Rectangle())
    }

    /// Figma's list of files.
    private func fileRow(_ item: Suggestion, selected: Bool) -> some View {
        HStack(spacing: Theme.Space.xs) {
            Image(systemName: "doc.text").font(Theme.font(12)).frame(width: 14.zoomed, height: 14.zoomed)
                .foregroundStyle(Theme.Palette.textSecondary)
                .accessibilityHidden(true)
            Text(item.name).font(Theme.Typeface.path)
                .foregroundStyle(selected ? Theme.Palette.textPrimary : Theme.Palette.textSecondary)
                .lineLimit(1)
                .truncationMode(.middle)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10.zoomed)
        .frame(height: 32.zoomed)
        .background(selected ? Theme.Palette.selection : .clear, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
        .padding(.vertical, 1.zoomed)
        .contentShape(Rectangle())
    }

    private func accept(_ item: Suggestion) {
        guard item.isFile else {
            text = item.name + " "
            skill?.wrappedValue = item.skill // After the text, which drops the skill of another name.
            return
        }
        if let mention { link?.insert(mention, path: item.name) }
    }

    /// A local monitor sees the keys before the text field does, so one
    /// implementation serves both the chat field and the prompt editor.
    private func watchKeys(_ on: Bool) {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        guard on else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let items = matches
            // The list can stay open while another field has the keys.
            if let link, event.window?.firstResponder !== link.textView { return event }
            // Leave modified keys alone (⌘↩ still starts the session).
            guard !items.isEmpty, !(event.window is OverlayPanel),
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
