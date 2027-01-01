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

/// Counts the lists that were read again on request, so that an open one shows it.
@MainActor
@Observable
final class SuggestionUpdates {
    static let shared = SuggestionUpdates()
    var count = 0
    /// Every listed `$skill` and `/command`, which messages show as mentions.
    var words: Set<String> = []
}

@MainActor
enum SuggestionCatalog {
    private static var cache: [String: (items: [Suggestion], read: Date)] = [:]
    /// Tabs of the same account and project share one question.
    private static var questions: [String: Task<[Suggestion], Never>] = [:]
    /// The newest question of each; an older reply is discarded.
    private static var latest: [String: Int] = [:]

    private static func key(_ agent: AgentID, _ directory: String, _ inLauncher: Bool) -> String {
        [agent.rawValue, directory, inLauncher ? "launcher" : ""].joined(separator: "\n")
    }

    /// The accounts and folders whose last question got no answer.
    private static var failures: Set<String> = []

    /// For the self-check.
    static func forget() { cache = [:] }

    static func failed(agent: AgentID, directory: String, inLauncher: Bool) -> Bool {
        failures.contains(key(agent, directory, inLauncher))
    }

    /// The last list, however old, to show while `load` reads a new one.
    static func known(agent: AgentID, directory: String, inLauncher: Bool) -> [Suggestion]? {
        cache[key(agent, directory, inLauncher)]?.items
    }

    /// A list older than a few seconds is read again, so new skills show without
    /// a relaunch. If that gets no answer, the last list stays.
    /// `inLauncher`: the launcher passes on plain text, and lists the folders itself.
    /// `force`: read now, not from what is known or already being asked.
    static func load(agent: AgentID, directory: String, inLauncher: Bool, force: Bool = false) async -> [Suggestion] {
        // Copilot has no list, and Codex's is not its list.
        guard agent.isConfigured, !agent.provider.speaksACP else { return [] }
        let key = key(agent, directory, inLauncher)
        if !force {
            if let cached = cache[key], -cached.read.timeIntervalSinceNow < 10 { return cached.items }
            if let running = questions[key] { return await running.value }
        }
        let token = (latest[key] ?? 0) + 1
        latest[key] = token
        let question = Task { () -> [Suggestion] in
            let found: [Suggestion]?
            if agent.provider == .claude {
                found = await Task.detached { claude(agent, directory: directory) }.value
            } else if !inLauncher {
                found = await askCodex(agent, in: directory, reload: force)
            } else {
                let home = agent.codexHome
                found = await Task.detached { codex(home: home, directory: directory) }.value
            }
            guard latest[key] == token else {
                if let newer = questions[key] { return await newer.value }
                return cache[key]?.items ?? []
            }
            questions[key] = nil
            guard let found else {
                failures.insert(key)
                return cache[key]?.items ?? []
            }
            failures.remove(key)
            cache[key] = (found, Date())
            let words = SuggestionUpdates.shared.words.union(found.map(\.name))
            if words != SuggestionUpdates.shared.words { SuggestionUpdates.shared.words = words }
            if force { SuggestionUpdates.shared.count += 1 }
            return found
        }
        questions[key] = question
        return await question.value
    }

    /// Accounts whose notice waits, so that one change reported by several
    /// chats is read once.
    private static var noticed: Set<String> = []

    /// Codex reported new or removed skills: reads the account's lists again.
    static func changed(_ agent: AgentID) {
        guard noticed.insert(agent.rawValue).inserted else { return }
        Task {
            try? await Task.sleep(for: .milliseconds(500))
            noticed.remove(agent.rawValue)
            for key in cache.keys {
                let parts = key.components(separatedBy: "\n")
                guard parts.count == 3, parts[0] == agent.rawValue, parts[2].isEmpty else { continue }
                Task { _ = await load(agent: agent, directory: parts[1], inLauncher: false, force: true) }
            }
        }
    }

    /// Why a message with chosen skills must not go yet, checked against the
    /// last list. A skill without a path was chosen before a relaunch.
    static func hold(_ draft: Draft, agent: AgentID, directory: String) -> String? {
        guard agent.provider == .codex, let first = draft.namedSkills.first else { return nil }
        let named = draft.namedSkills
        if let old = named.first(where: { $0.path.isEmpty }) { return "Choose $\(old.name) again, or delete its name." }
        let key = key(agent, directory, false)
        guard !failures.contains(key), let list = cache[key]?.items else {
            Task { _ = await load(agent: agent, directory: directory, inLauncher: false, force: true) }
            return "AgentPier couldn’t check $\(first.name). Try again, or delete its name."
        }
        return named.first { skill in !list.contains { $0.skill == skill } }
            .map { "$\($0.name) is no longer available. Choose it again, or delete its name." }
    }

    static let mcpCommand = Suggestion(name: "/mcp", detail: "See and control MCP servers")
    static func isMcpCommand(_ text: String) -> Bool { text.trimmingCharacters(in: .whitespacesAndNewlines) == mcpCommand.name }

    /// The `initialize` reply lists every command, skill and plugin command
    /// Claude accepts in this project. No model call is made.
    private nonisolated static func claude(_ agent: AgentID, directory: String) -> [Suggestion]? {
        let reply = ClaudeHandshake.run(agent, directory: directory, timeout: 30)
        if let reply { DispatchQueue.main.async { MainActor.assumeIsolated { KeySources.shared.note(reply, agent: agent, directory: directory) } } }
        return (reply?["commands"] as? [[String: Any]])?.compactMap { entry in
            (entry["name"] as? String).map {
                Suggestion(name: "/" + $0, detail: entry["description"] as? String ?? "")
            }
        }
    }

    /// The skills that Codex itself finds for the account and the folder. This
    /// needs no conversation and starts no turn. Nil if it does not answer.
    private static func askCodex(_ agent: AgentID, in directory: String, reload: Bool) async -> [Suggestion]? {
        let environment = agent.processEnvironment
        return await Task.detached { () -> [Suggestion]? in
            guard let codex = ExecutableLocator.find("codex") else { return nil }
            // Without folders, Codex takes the one that it runs in.
            let reply = try? AppServerSession.run(codexPath: codex, environment: environment, directory: directory, timeout: 20) { call in
                try call("skills/list", reload ? ["forceReload": true] : [:])
            }
            return reply.map { skills(in: $0) }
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
    /// Takes the chosen skills. Nil in the launcher, which sends only text.
    var skills: Binding<[Skill]>?

    @State private var files: [Suggestion] = []
    /// The commands or skills, and the account and folder that they belong to.
    @State private var loaded: (place: String, items: [Suggestion])?
    /// Of the rows, where some are higher.
    @State private var rowsHeight: CGFloat = 0
    @State private var selected = 0
    @State private var dismissed: String?
    @State private var monitor: Any?
    /// The `place` that is being asked, and the one whose question failed.
    @State private var loading: String?
    @State private var failed: String?
    /// Presses of refresh, and those already read for. A change of place cancels
    /// the reading with its task.
    @State private var refreshes = 0
    @State private var refreshed = 0

    /// Codex's skills go with a message, so `$` lists them for the word at the
    /// cursor. Elsewhere a list is for a message that is one word.
    private var wordwise: Bool { agent.provider == .codex && skills != nil && link != nil }
    private var mention: Mention? {
        guard focused, let cursor = link?.cursor else { return nil }
        // The cursor counts in the shown text, which hides the addresses of links.
        let shown = link?.textView?.string ?? text
        return Mention(in: shown, cursor: cursor) ?? (wordwise ? Mention(in: shown, cursor: cursor, skill: true) : nil)
    }
    /// The `$` word at the cursor.
    private var skillWord: Mention? { mention.flatMap { $0.isSkill ? $0 : nil } }

    private var place: String { agent.rawValue + "\n" + (directory ?? "") }
    private var all: [Suggestion] {
        let listed = loaded.flatMap { $0.place == place ? $0.items : nil } ?? []
        // AgentPier's own, which opens the MCP tab. The launcher starts the CLI, which has its own.
        guard skills != nil, !agent.provider.speaksACP else { return listed }
        return [SuggestionCatalog.mcpCommand] + listed.filter { $0.name != SuggestionCatalog.mcpCommand.name }
    }
    /// A command or skill is being typed. Each time that starts, the list is checked again.
    private var querying: Bool { focused && (mention?.isSkill ?? (SuggestionCatalog.query(in: text) != nil)) }
    /// Codex is asked by starting it, so not before its list is needed.
    private var needsList: Bool { skills == nil || agent.provider != .codex || querying }

    private func loadList(force: Bool = false) async {
        guard needsList else { return }
        let place = place, inLauncher = skills == nil
        let folder = directory ?? FileManager.default.homeDirectoryForCurrentUser.path
        if let known = SuggestionCatalog.known(agent: agent, directory: folder, inLauncher: inLauncher) { show(known, for: place) }
        loading = place
        let found = await SuggestionCatalog.load(agent: agent, directory: folder, inLauncher: inLauncher, force: force)
        if loading == place { loading = nil }
        guard !Task.isCancelled else { return }
        failed = SuggestionCatalog.failed(agent: agent, directory: folder, inLauncher: inLauncher) ? place : nil
        show(found, for: place)
    }

    /// A list that changes while open keeps the row that was selected.
    private func show(_ items: [Suggestion], for place: String) {
        guard loaded?.place != place || loaded?.items != items else { return }
        let current = matches.indices.contains(selected) ? matches[selected].id : nil
        loaded = (place, items)
        if let row = matches.firstIndex(where: { $0.id == current }) { selected = row } else { selectChosen() }
    }

    /// The first row, or the skill that the message already has for the typed
    /// name: Return must not replace it with another one of the same name.
    private func selectChosen() {
        let chosen = skills?.wrappedValue.first { $0.name == skillWord?.query }
        selected = chosen.flatMap { chosen in matches.firstIndex { $0.skill == chosen } } ?? 0
    }

    private var matches: [Suggestion] {
        guard focused, text != dismissed else { return [] }
        if let mention { return mention.isSkill ? SuggestionCatalog.matches("$" + mention.query, in: all) : files }
        return wordwise && text.hasPrefix("$") ? [] : SuggestionCatalog.matches(text, in: all)
    }

    private var fileQuery: String? { mention.flatMap { $0.isSkill ? nil : $0.query } }

    private func findFiles() async {
        guard let query = fileQuery, let directory else { files = []; return }
        let found = await ProjectFiles.shared.matches(query, in: directory).map { Suggestion(name: $0, detail: "", isFile: true) }
        if fileQuery == query, files != found { (files, selected) = (found, 0) }
    }

    /// What Terminal says above the rows.
    private enum Status { case ready, loading, refreshing, empty, failed, outdated, unsupported }

    /// Nil where there is nothing to say: files, no skill being typed, or the
    /// launcher in Default.
    private var status: Status? {
        guard Theme.isTerminal || skills != nil, querying, text != dismissed else { return nil }
        if agent.provider.speaksACP { return .unsupported }
        let listed = loaded.flatMap { $0.place == place ? $0.items : nil }
        let any = listed?.isEmpty == false
        if loading == place { return any ? .refreshing : .loading }
        if failed == place { return any ? .outdated : .failed }
        guard listed != nil else { return nil }
        return any ? .ready : .empty
    }

    var body: some View {
        let items = matches
        // With no row, "ready" has nothing to say. A filter must not hide the other states.
        let status = status.flatMap { items.isEmpty && $0 == .ready ? nil : $0 }
        let visible = !items.isEmpty || status != nil
        VStack(spacing: 0) {
            if let status {
                if Theme.isTerminal { terminalBox(status, items) } else { defaultBox(status, items) }
            } else if !items.isEmpty {
                list(items, maxHeight: maxHeight)
                    .background(items[0].isFile ? Theme.Palette.popoverBackground : Theme.Palette.elevated, in: shape(items[0]))
                    .overlay(shape(items[0]).stroke(items[0].isFile ? Theme.Palette.borderStrong : Theme.Palette.border))
            }
        }
        .task(id: [place, "\(needsList)", "\(querying)", "\(refreshes)", "\(SuggestionUpdates.shared.count)"]) {
            let force = refreshes != refreshed
            refreshed = refreshes
            await loadList(force: force)
        }
        .task(id: fileQuery) { await findFiles() }
        .task(id: fileQuery != nil) {
            guard fileQuery != nil, let directory else { return }
            await ProjectFiles.shared.refresh(directory)
            await findFiles()
        }
        .onChange(of: text) { selectChosen() }
        // The cursor is known a moment after the text.
        .onChange(of: skillWord) { selectChosen() }
        .onChange(of: place) { link?.generation += 1 }
        .onChange(of: visible, initial: true) { _, visible in watchKeys(visible) }
        // A tab that comes back into the window appears again.
        .onAppear { watchKeys(visible) }
        .onDisappear { watchKeys(false) }
    }

    /// What the list cannot show by its rows.
    private func message(_ status: Status) -> String? {
        switch status {
        case .ready: nil
        case .loading: "loading skills"
        case .refreshing: "refreshing"
        case .empty: "no skills found"
        case .failed: "couldn’t load skills"
        case .outdated: "couldn’t refresh, this list may be outdated"
        case .unsupported: "skills aren’t available for \(agent.provider.name)"
        }
    }

    /// Chats only: the launcher lists folders itself.
    private func refreshButton(_ status: Status) -> some View {
        let failed = status == .failed || status == .outdated
        return Button {
            refreshes += 1
        } label: {
            Text(Theme.isTerminal ? (failed ? "[ try again ]" : "[ refresh ]") : (failed ? "Try again" : "Refresh"))
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.Palette.textSecondary)
        .fixedSize()
        .accessibilityLabel(failed ? "Try again" : "Refresh")
    }

    private func defaultBox(_ status: Status, _ items: [Suggestion]) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: Theme.Space.sm) {
                if let message = message(status) {
                    Text(message).foregroundStyle(status == .failed || status == .outdated ? Theme.Palette.warning : Theme.Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if status != .unsupported, status != .loading, status != .refreshing { refreshButton(status) }
            }
            .font(Theme.Typeface.secondary)
            .padding(.horizontal, Theme.Space.sm)
            .padding(.vertical, 6.zoomed)
            if !items.isEmpty { list(items, maxHeight: max(32.zoomed, maxHeight - 28.zoomed)) }
        }
        .background(Theme.Palette.elevated, in: RoundedRectangle(cornerRadius: Theme.Radius.popover))
        .overlay(RoundedRectangle(cornerRadius: Theme.Radius.popover).stroke(Theme.Palette.border))
    }

    /// Figma's skills list: what the list is and how old, the rows, and their keys.
    private func terminalBox(_ status: Status, _ items: [Suggestion]) -> some View {
        VStack(spacing: 0) {
            terminalHeader(status)
            if !items.isEmpty {
                Theme.Palette.divider.frame(height: 1)
                // The header and the keys take their room from the rows.
                list(items, maxHeight: max(32.zoomed, maxHeight - 56.zoomed))
                Theme.Palette.divider.frame(height: 1)
                Text("↑↓ move  ⏎ use  esc close")
                    .font(Theme.Typeface.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Theme.Space.sm)
                    .padding(.vertical, 4.zoomed)
                    .accessibilityHidden(true)
            }
        }
        .background(Theme.Palette.windowBackground)
        .overlay(Rectangle().stroke(agent.accent))
    }

    private func terminalHeader(_ status: Status) -> some View {
        let count = loaded.flatMap { $0.place == place ? $0.items.count : nil } ?? 0
        let project = directory.map { " in " + ($0 as NSString).lastPathComponent } ?? ""
        return HStack(spacing: Theme.Space.xs) {
            Text("❯").foregroundStyle(Theme.Palette.success).accessibilityHidden(true)
            Text("skills").fontWeight(.bold).foregroundStyle(Theme.Palette.textPrimary)
            if count > 0 {
                Text("\(count) available\(project)").foregroundStyle(Theme.Palette.textMuted)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 0)
            switch status {
            case .ready: EmptyView()
            case .loading, .refreshing:
                Text("⠹ " + (message(status) ?? ""))
                    .foregroundStyle(Theme.Palette.focus)
                    .accessibilityLabel(status == .loading ? "Loading skills" : "Refreshing skills")
            case .empty, .unsupported: Text(message(status) ?? "").foregroundStyle(Theme.Palette.textMuted)
            case .failed, .outdated:
                Text("! " + (message(status) ?? ""))
                    .foregroundStyle(Theme.Palette.warning)
                    .fixedSize(horizontal: false, vertical: true)
                    .layoutPriority(1)
                    .accessibilityLabel(message(status) ?? "")
            }
            if status == .failed || status == .outdated || skills != nil && (status == .ready || status == .empty) {
                refreshButton(status)
            }
        }
        .font(Theme.Typeface.secondary)
        .lineLimit(2)
        .padding(.horizontal, Theme.Space.sm)
        .padding(.vertical, 6.zoomed)
    }

    private func list(_ items: [Suggestion], maxHeight: CGFloat) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        Button { accept(item) } label: {
                            if item.isFile {
                                fileRow(item, selected: index == selected)
                            } else if Theme.isTerminal {
                                terminalRow(item, selected: index == selected)
                            } else {
                                commandRow(item, selected: index == selected)
                            }
                        }
                        .buttonStyle(.plain)
                        .help(item.isFile ? item.name : item.detail)
                        .accessibilityAddTraits(index == selected ? .isSelected : [])
                        .id(item.id)
                    }
                }
                .padding(Theme.isTerminal && !items[0].isFile ? 0 : (items[0].isFile ? 6 : 4).zoomed)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { rowsHeight = $0 }
            }
            .frame(height: min(max((items[0].isFile ? CGFloat(items.count) * 34 + 10 : CGFloat(items.count) * 28 + 8).zoomed,
                                   Theme.isTerminal || items.contains { $0.place != nil } ? rowsHeight : 0), 232.zoomed, maxHeight))
            .onAppear { if selected > 0, items.indices.contains(selected) { proxy.scrollTo(items[selected].id) } }
            .onChange(of: selected) {
                if items.indices.contains(selected) { proxy.scrollTo(items[selected].id) }
            }
        }
    }

    /// Name and description in columns. The selected row shows all of its
    /// description and, where Codex tells it, the file.
    private func terminalRow(_ item: Suggestion, selected: Bool) -> some View {
        let source = item.place ?? (selected ? item.skill.map { ($0.path as NSString).abbreviatingWithTildeInPath } : nil)
        return VStack(alignment: .leading, spacing: 2.zoomed) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.xs) {
                Text(item.name).font(Theme.Typeface.path).fontWeight(selected ? .bold : .regular)
                    .foregroundStyle(Theme.Palette.focus)
                    .lineLimit(1)
                    .frame(minWidth: 172.zoomed, alignment: .leading)
                    .layoutPriority(1)
                Text(item.detail.directed).font(Theme.Typeface.secondary)
                    .foregroundStyle(selected ? Theme.Palette.textSecondary : Theme.Palette.textMuted)
                    .multilineTextAlignment(.leading)
                    .lineLimit(selected ? nil : 1)
                    .fixedSize(horizontal: false, vertical: selected)
                Spacer(minLength: 0)
            }
            if let source {
                Text(source).font(Theme.Typeface.caption)
                    .foregroundStyle(Theme.Palette.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, Theme.Space.md)
        .padding(.vertical, 6.zoomed)
        .frame(minHeight: 32.zoomed)
        .background(selected ? Theme.Palette.selection : .clear)
        .overlay(alignment: .leading) { if selected { agent.accent.frame(width: 3.zoomed) } }
        .contentShape(Rectangle())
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
                Text(item.detail.directed).font(Theme.Typeface.secondary)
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
        if item.isFile {
            if let mention { link?.insert(Mention.text(for: item.name), replacing: mention.range) }
        } else if let skill = item.skill, let skills, let link {
            // The word at the cursor, or else a `/` word that is the whole message.
            link.choose(skill, replacing: mention?.range ?? NSRange(location: 0, length: text.utf16.count), in: skills)
        } else {
            text = item.name + " "
        }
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
            // Leave modified keys alone (⌘↩ still adds a line).
            // A box with no row only takes Esc.
            guard !items.isEmpty || (event.keyCode == 53 && status != nil), !(event.window is OverlayPanel),
                  event.modifierFlags.isDisjoint(with: [.command, .option, .control, .shift])
            else { return event }
            let current = max(0, min(selected, items.count - 1))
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
