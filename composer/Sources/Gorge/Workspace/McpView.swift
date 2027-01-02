import SwiftUI

/// The MCP tab: Figma frame 04m.
struct McpView: View {
    let store: SessionStore
    let chat: Session

    private var list: McpList { chat.mcp }
    private var provider: String { chat.agent.provider.name }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Again when the account changes, or the agent starts.
            .task(id: "\(chat.id) \(chat.agent.id) \(chat.locked)") { await list.load() }
    }

    @ViewBuilder private var content: some View {
        if list.unreadable {
            PanelMessage(icon: "server.rack", title: "Cannot read the MCP servers",
                         text: "\(provider) did not answer.", action: "Try Again") {
                Task { await list.load() }
            }
        } else if let servers = list.servers {
            if servers.isEmpty {
                PanelMessage(icon: "server.rack", title: "No MCP servers",
                             text: "\(provider) has none for this project. Add them with `\(chat.agent.provider.rawValue) mcp add`.")
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(servers) { server in
                            row(server)
                            Hairline(.horizontal)
                        }
                        Text(chat.agent.provider == .claude
                             ? "Saved by Claude for this project."
                             : "Saved by Codex for this account, in all projects.")
                            .font(Theme.Typeface.secondary)
                            .foregroundStyle(Theme.Palette.textMuted)
                            .padding(.top, Theme.Space.sm)
                    }
                    .padding(.horizontal, 14.zoomed)
                }
            }
        } else {
            VStack(spacing: Theme.Space.xs) {
                ProgressView().controlSize(.small)
                Text("Reading MCP servers…").font(Theme.Typeface.control).foregroundStyle(Theme.Palette.textSecondary)
            }
        }
    }

    private func row(_ server: McpServer) -> some View {
        let name = server.name
        let switching = list.switching[name]
        let signingIn = list.signingIn.contains(name), reconnecting = list.reconnecting.contains(name)
        let working = switching != nil || signingIn || reconnecting
        let (text, colour, dot) = appearance(server.state)
        let state = signingIn ? "Finish signing in in your browser…"
            : reconnecting || switching == true ? "Connecting…" : switching == false ? "Turning off…" : text
        return HStack(alignment: .center, spacing: Theme.Space.xs) {
            Group {
                if working {
                    ProgressView().controlSize(.mini)
                } else {
                    Circle().fill(dot).frame(width: 8.zoomed, height: 8.zoomed)
                }
            }
            .frame(width: 10.zoomed)
            .accessibilityHidden(true)
            // The button goes below where it would crush the words.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Space.xs) {
                    words(server, state, working ? Theme.Palette.textSecondary : colour)
                        .frame(minWidth: 130.zoomed, idealWidth: 130.zoomed, maxWidth: .infinity, alignment: .leading)
                    if !working { action(server) }
                }
                VStack(alignment: .leading, spacing: Theme.Space.xxs) {
                    words(server, state, working ? Theme.Palette.textSecondary : colour)
                    if !working { action(server) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Toggle(name, isOn: Binding(
                get: { switching ?? (server.state != .off) },
                set: { on in Task { await list.set(server, on: on, among: store.sessions) } }))
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
                .tint(chat.agent.accent)
                .disabled(working || server.locked != nil)
        }
        .padding(.vertical, Theme.Space.sm)
    }

    private func words(_ server: McpServer, _ state: String, _ colour: Color) -> some View {
        VStack(alignment: .leading, spacing: 2.zoomed) {
            Text(server.name).font(Theme.Typeface.control).foregroundStyle(Theme.Palette.textPrimary)
                .lineLimit(1).truncationMode(.middle).help(server.name)
            Text(state).font(Theme.Typeface.secondary).foregroundStyle(colour)
                .lineLimit(4).help(state)
            if let note = list.errors[server.name].flatMap({ state.contains($0) ? nil : $0 }) {
                Text(note).font(Theme.Typeface.secondary).foregroundStyle(Theme.Palette.error)
                    .lineLimit(4).help(note)
            }
            if let locked = server.locked {
                Text(locked).font(Theme.Typeface.secondary).foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private func action(_ server: McpServer) -> some View {
        if server.state == .signInNeeded {
            PushButton(title: "Sign In") { Task { await list.signIn(server.name, among: store.sessions) } }.fixedSize()
        } else if case .failed = server.state {
            PushButton(title: "Reconnect") { Task { await list.reconnect(server.name) } }.fixedSize()
        }
    }

    /// The state in words, their colour and the dot's.
    private func appearance(_ state: McpServer.State) -> (String, Color, Color) {
        let quiet = Theme.Palette.textSecondary
        return switch state {
        case .connected(let tools): ("Connected · \(tools) tool\(tools == 1 ? "" : "s")", quiet, Theme.Palette.success)
        case .signInNeeded: ("Sign-in needed", Theme.Palette.warning, Theme.Palette.warning)
        case .connecting: ("Connecting…", quiet, Theme.Palette.textMuted)
        case .off: ("Off", quiet, Theme.Palette.textMuted)
        case .on: ("On", quiet, Theme.Palette.success)
        case .failed(let reason): ("Failed: \(reason)", Theme.Palette.error, Theme.Palette.error)
        }
    }
}
