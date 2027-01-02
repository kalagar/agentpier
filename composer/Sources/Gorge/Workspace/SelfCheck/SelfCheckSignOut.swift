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
        var reads: [AgentID] = [], offline = false
        let auth = AuthModel { agent in
            try await MainActor.run {
                reads.append(agent)
                if offline { throw Usage.Unavailable() }
                return Usage(limits: [.init(title: agent.rawValue, percent: reads.count)])
            }
        }
        func titles() -> [String?] { [one, two].map { auth.usage[$0]?.usage?.limits.first?.title } }
        func settle(_ count: Int) { wait { !auth.checking && reads.count >= count && !auth.readingUsage } }
        auth.refresh()
        wait { !auth.checking }
        precondition(isIn(auth, one) == true && isIn(auth, two) == true)

        // Each account shows its own usage. Recent values are read again only by Refresh and a newly opened window.
        settle(2)
        precondition(titles() == ["one", "two"] && reads.count == 2)
        auth.refresh()
        settle(2)
        precondition(reads.count == 2)
        auth.refresh(usage: true)
        auth.refresh() // Takes over the check, but the usage is still read.
        settle(4)
        precondition(reads.count == 4 && Set(reads.suffix(2)) == [one, two])
        // A failed read leaves no old value.
        offline = true
        auth.refresh(usage: true)
        settle(6)
        precondition(titles() == [nil, nil] && auth.usage.count == 2)
        offline = false
        auth.open()
        precondition(auth.usage.isEmpty)
        settle(8)
        precondition(titles() == ["one", "two"] && reads.count == 8)

        // An older, slower check must not bring "signed in" back.
        set(slow, true)
        auth.refresh()
        wait { !FileManager.default.fileExists(atPath: slow.path) }
        auth.signOut(one)
        wait { isIn(auth, one) != nil }
        precondition(isIn(auth, one) == false)
        wait { !auth.checking }
        precondition(isIn(auth, one) == false && isIn(auth, two) == true && auth.failure == nil)
        precondition(auth.usage[one] == nil && titles()[1] == "two")

        // The same for a sign-in that ends while a check runs.
        set(slow, true)
        auth.refresh()
        wait { !FileManager.default.fileExists(atPath: slow.path) }
        set(signedIn[0], true)
        auth.refresh()
        wait { !auth.checking }
        precondition(isIn(auth, one) == true)
        settle(9)
        precondition(titles() == ["one", "two"] && reads.count == 9) // Only of the account that came back.

        // A failed sign-out says why, and the account shows its real state.
        for (logout, reason) in [("echo 'No connection' >&2; exit 1", "No connection"), ("exit 3", "`claude` ended with error 3."),
                                 ("true", "The account is still signed in.")] {
            auth.failure = nil
            use(logout: logout)
            auth.signOut(one)
            wait { auth.failure != nil }
            precondition(auth.failure == .init(title: "Could not sign out of one", reason: reason) && isIn(auth, one) == true)
        }

        // Old usage is read again by a plain check, which an open window repeats.
        wait { !auth.checking && !auth.readingUsage }
        let before = reads.count
        auth.refresh()
        settle(before)
        precondition(reads.count == before)
        auth.usageAge = 0
        auth.refresh()
        settle(before + 2)
        precondition(reads.count == before + 2 && Set(reads.suffix(2)) == [one, two])
    }
}
