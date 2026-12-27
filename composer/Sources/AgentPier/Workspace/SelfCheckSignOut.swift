import Foundation

extension SessionHistory {
    /// The accounts in Settings, with a stub that keeps its sign-in in a file.
    @MainActor
    static func checkSignOut(in folder: URL, stub: (String) -> Void, wait: (() -> Bool) -> Void) {
        let accounts = AccountRegistry.accounts
        defer { AccountRegistry.accounts = accounts }
        let homes = ["one", "two"].map { folder.appendingPathComponent($0) }
        for home in homes { try! FileManager.default.createDirectory(at: home, withIntermediateDirectories: true) }
        AccountRegistry.accounts = zip(["one", "two"], homes).map { AccountConfig(id: $0, provider: .claude, label: $0, home: $1.path) }
        let one = AgentID(rawValue: "one"), two = AgentID(rawValue: "two")
        let signedIn = homes.map { $0.appendingPathComponent("signed-in") }, slow = homes[0].appendingPathComponent("slow")
        func set(_ file: URL, _ on: Bool) {
            if on { try! Data().write(to: file) } else { try? FileManager.default.removeItem(at: file) }
        }
        /// `logout` is what the stub does to sign out. A slow check answers what was true when it began.
        func use(logout: String) {
            stub(#"""
            cd "$CLAUDE_CONFIG_DIR" || exit 9
            case "$*" in
            "auth status") answer=false; [ -f signed-in ] && answer=true
              if [ -f slow ]; then rm slow; sleep 1; fi
              echo "{\"loggedIn\":$answer}";;
            "auth logout") \#(logout);;
            esac
            """#)
        }
        func isIn(_ auth: AuthModel, _ agent: AgentID) -> Bool? { auth.statuses[agent]?.loggedIn }

        signedIn.forEach { set($0, true) }
        use(logout: "rm signed-in")
        let auth = AuthModel()
        auth.refresh()
        wait { !auth.checking }
        precondition(isIn(auth, one) == true && isIn(auth, two) == true)

        // An older, slower check must not bring "signed in" back.
        set(slow, true)
        auth.refresh()
        wait { !FileManager.default.fileExists(atPath: slow.path) }
        auth.signOut(one)
        wait { isIn(auth, one) != nil }
        precondition(isIn(auth, one) == false)
        wait { !auth.checking }
        precondition(isIn(auth, one) == false && isIn(auth, two) == true && auth.failure == nil)

        // The same for a sign-in that ends while a check runs.
        set(slow, true)
        auth.refresh()
        wait { !FileManager.default.fileExists(atPath: slow.path) }
        set(signedIn[0], true)
        auth.refresh()
        wait { !auth.checking }
        precondition(isIn(auth, one) == true)

        // A failed sign-out says why, and the account shows its real state.
        for (logout, reason) in [("echo 'No connection' >&2; exit 1", "No connection"), ("exit 3", "`claude` ended with error 3."),
                                 ("true", "The account is still signed in.")] {
            auth.failure = nil
            use(logout: logout)
            auth.signOut(one)
            wait { auth.failure != nil }
            precondition(auth.failure == .init(title: "Could not sign out of one", reason: reason) && isIn(auth, one) == true)
        }
    }
}
