import SwiftUI

struct SettingsView: View {
    @State private var auth = AuthModel()
    /// Opens a window that runs the account's login command.
    let onSignIn: (AgentID) -> Void
    @State private var confirmSignOut: AgentID?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Accounts").font(Theme.font(17, .bold))
                Spacer()
                if auth.checking { ProgressView().controlSize(.small).zoomedControl() }
                PushButton(title: "Refresh", icon: "arrow.clockwise") { auth.refresh() }
                    .disabled(auth.checking)
            }
            .padding(.all, Zoom.shared.percent == 100 ? nil : 16.zoomed)
            Divider()
            List(AgentID.allCases) { agent in
                Group {
                    if Zoom.shared.percent > 100 {
                        // The state moves below the name where one line would be cut.
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 12.zoomed) { name(agent); Spacer(); state(agent) }
                            VStack(alignment: .leading, spacing: 8.zoomed) {
                                HStack(spacing: 12.zoomed) { name(agent) }
                                HStack(spacing: 12.zoomed) { state(agent, leading: true) }
                            }
                        }
                    } else {
                        HStack(spacing: 12.zoomed) { name(agent); Spacer(); state(agent) }
                    }
                }
                .padding(.vertical, 4.zoomed)
            }
        }
        .confirmationDialog("Sign out of \(confirmSignOut?.label ?? "")?",
                            isPresented: Binding(get: { confirmSignOut != nil }, set: { if !$0 { confirmSignOut = nil } }),
                            titleVisibility: .visible) {
            Button("Sign out", role: .destructive) { if let a = confirmSignOut { auth.signOut(a) } }
        } message: {
            Text("Running sessions on this account may stop working. You can sign in again later.")
        }
        .zoomedDefaults()
        .frame(minWidth: 520, minHeight: 320)
        .onAppear { auth.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            auth.refresh()
        }
    }

    @ViewBuilder private func name(_ agent: AgentID) -> some View {
        AgentTile(agent: agent, size: 32)
        VStack(alignment: .leading, spacing: 2.zoomed) {
            Text(agent.label).font(Theme.font(13, .bold))
            Text(agent.descriptor).font(Theme.font(10)).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func state(_ agent: AgentID, leading: Bool = false) -> some View {
        if let status = auth.statuses[agent] {
            VStack(alignment: leading ? .leading : .trailing, spacing: 2.zoomed) {
                let text = status.loggedIn ? "Signed in" : "Signed out"
                let icon = status.loggedIn ? "checkmark.circle.fill" : "xmark.circle"
                Group {
                    // In a list, a label's icon has a fixed width.
                    if Zoom.shared.percent == 100 {
                        Label(text, systemImage: icon)
                    } else {
                        HStack(spacing: 6.zoomed) { Image(systemName: icon).accessibilityHidden(true); Text(text) }
                    }
                }
                    .font(Theme.Typeface.standard)
                    .foregroundStyle(status.loggedIn ? Theme.Palette.success : .secondary)
                Text(status.detail).font(Theme.font(10)).foregroundStyle(.secondary)
            }
            if status.loggedIn { PushButton(title: "Sign out") { confirmSignOut = agent } }
            else { PushButton(title: "Sign in") { onSignIn(agent) } }
        } else {
            ProgressView().controlSize(.small).zoomedControl()
        }
    }
}
