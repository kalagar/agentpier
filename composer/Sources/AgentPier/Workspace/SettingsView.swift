import SwiftUI

struct SettingsView: View {
    @State private var auth = AuthModel()
    /// Opens a window that runs the account's login command.
    let onSignIn: (AgentID) -> Void
    @State private var confirmSignOut: AgentID?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Accounts").font(.title2.bold())
                Spacer()
                if auth.checking { ProgressView().controlSize(.small) }
                Button("Refresh", systemImage: "arrow.clockwise") { auth.refresh() }
                    .disabled(auth.checking)
            }
            .padding()
            Divider()
            List(AgentID.allCases) { agent in
                let status = auth.statuses[agent]
                HStack(spacing: 12) {
                    Circle().fill(agent.accent).frame(width: 10, height: 10)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(agent.label).font(.headline)
                        Text(agent.descriptor).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if let status {
                        VStack(alignment: .trailing, spacing: 2) {
                            Label(status.loggedIn ? "Signed in" : "Signed out",
                                  systemImage: status.loggedIn ? "checkmark.circle.fill" : "xmark.circle")
                                .foregroundStyle(status.loggedIn ? Theme.Palette.success : .secondary)
                            Text(status.detail).font(.caption).foregroundStyle(.secondary)
                        }
                        if status.loggedIn { Button("Sign out") { confirmSignOut = agent } }
                        else { Button("Sign in") { onSignIn(agent) } }
                    } else {
                        ProgressView().controlSize(.small)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .confirmationDialog("Sign out of \(confirmSignOut?.label ?? "")?",
                            isPresented: Binding(get: { confirmSignOut != nil }, set: { if !$0 { confirmSignOut = nil } }),
                            titleVisibility: .visible) {
            Button("Sign out", role: .destructive) { if let a = confirmSignOut { auth.signOut(a) } }
        } message: {
            Text("Running sessions on this account may stop working. You can sign in again later.")
        }
        .frame(minWidth: 520, minHeight: 320)
        .onAppear { auth.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            auth.refresh()
        }
    }
}
