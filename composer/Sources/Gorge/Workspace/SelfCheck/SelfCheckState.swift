import AppKit
import SwiftUI
import os

extension SessionHistory {
    static func checkTabs() {
        var turn = TurnState()
        func state(asking: Bool = false, ended: Bool = false, front: Bool = false, seen: Int = 0)
            -> TabState
        {
            TabState(turn: turn, asking: asking, ended: ended, front: front, seen: seen)
        }
        precondition(state() == .idle)
        turn.busy = true
        precondition(
            state() == .working && state(asking: true) == .needsYou
                && state(asking: true, ended: true) == .stopped)
        turn.busy = true  // A second message during the turn does not end it.
        precondition(turn.finished == 0)
        turn.busy = false
        precondition(state() == .finished && state(front: true) == .idle && state(seen: 1) == .idle)
        turn.busy = true
        turn.stopped = true
        precondition(state() == .working)
        turn.busy = false
        precondition(turn.finished == 1 && state(front: true) == .stopped && state() == .stopped)
        turn.busy = true
        turn.busy = false
        precondition(turn.finished == 2 && state(seen: 1) == .finished)
    }

    static func checkAttention() {
        typealias Mark = Attention.Mark
        let done = Mark(finished: 1), asking = Mark(asks: ["a"])
        precondition(done.event(since: Mark(), busy: false) == .finished)
        precondition(done.event(since: Mark(), busy: true) == nil && done.event(since: done, busy: false) == nil)
        precondition(asking.event(since: Mark(), busy: true) == .needsYou && asking.event(since: asking, busy: true) == nil)
        precondition(Mark(asks: ["b"]).event(since: asking, busy: true) == .needsYou)
    }

    /// The folders do not exist, so no agent starts.
    @MainActor
    static func checkStore() {
        let store = SessionStore()
        let a = Project(path: "/nonexistent/a", lastOpened: nil, isFavorite: false)
        let b = Project(path: "/nonexistent/b", lastOpened: nil, isFavorite: false)
        [a, b, a].forEach { store.open($0) }
        precondition(store.projects == [a, b] && store.selectedProject == a && store.isMissing(a))

        let tabs = (0..<3).map { _ in unstarted(in: a) }
        tabs.forEach(store.add)
        precondition(store.selected === tabs[2])
        store.select(tabs[1])
        store.select(path: b.path)
        precondition(store.selected == nil && store.tabs(of: b).isEmpty)
        store.select(path: a.path)
        precondition(store.selected === tabs[1])
        store.close(tabs[1])
        precondition(store.selected === tabs[2])
        store.close(tabs[2])
        precondition(store.selected === tabs[0])
        store.remove(a)
        precondition(store.projects == [b] && store.sessions.isEmpty && store.selectedProject == b)

        let chat = DeferredChat(project: a) { _ in
            preconditionFailure("started in a missing folder")
        }
        precondition(!chat.send("one") && !chat.send("two") && !chat.started)
        precondition(chat.items.map(\.text) == [a.missingText])
    }

    /// Pinned tabs come first, and the pin outlives the tab and the app.
    @MainActor
    static func checkPins() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let project = Project(path: "/nonexistent/pins", lastOpened: nil, isFavorite: false), agent = AgentID.fallback
        func chat(_ id: String) -> Session {
            let chat = DeferredChat(restoring: id, agent: agent, project: project) { _ in preconditionFailure("started") }
            return Session(id: UUID(), agent: agent, project: project, preference: LaunchPreference(), chat: chat)
        }
        let listed = ["c1", "c2"].map { PastConversation(id: $0, agent: agent, title: $0, last: .distantPast) }
        let store = SessionStore(folder: folder)
        store.open(project)
        let tabs = [chat("c1"), chat("c2")]
        tabs.forEach(store.add)
        tabs[1].pinned = true
        precondition(store.tabs(of: project).map(\.id) == [tabs[1].id, tabs[0].id])
        precondition(store.pinned(in: project, listed: listed).map(\.id) == ["c2"] && store.isPinned(listed[1]))

        store.close(tabs[1])
        precondition(store.pins.map(\.id) == ["c2"] && store.pinned(in: project, listed: listed).map(\.id) == ["c2"])
        precondition(store.takeClosed(listed[1])?.tab.pinned == nil)
        store.pin(listed[0], in: project, true)
        precondition(tabs[0].pinned && store.pins.count == 1)
        store.save()
        let saved = SessionStore(folder: folder).load().saved
        precondition(saved.pins == store.pins && saved.tabs?.map(\.pinned) == [true])

        // Its new tab takes the pin.
        let again = chat("c2")
        store.add(again)
        precondition(again.pinned && store.pins.isEmpty)
        store.pin(listed[1], in: project, false)
        precondition(!again.pinned && !store.isPinned(listed[1]))
        again.pinned = true
        store.close(again)
        store.remove(project)
        precondition(store.pins.isEmpty)
    }

    /// In a temporary folder, with projects that do not exist, so nothing starts.
    @MainActor
    static func checkSavedState() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        DaysLog.fileURL = folder.appendingPathComponent("days.txt")
        func write(_ text: String, _ name: String) {
            try! Data(text.utf8).write(to: folder.appendingPathComponent(name))
        }
        func read(_ name: String) -> String? {
            try? String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)
        }
        func files() -> [String] {
            try! FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
        }
        let a = Project(path: "/nonexistent/a", lastOpened: nil, isFavorite: false)
        let b = Project(path: "/nonexistent/b", lastOpened: nil, isFavorite: false)

        // Everything comes back as it was written.
        let store = SessionStore(folder: folder)
        precondition(store.load().saved.tabs(with: []).isEmpty)
        [b, a].forEach { store.open($0) }
        let agent = AgentID(rawValue: "removed-account")
        func chat(_ id: String) -> DeferredChat {
            DeferredChat(restoring: id, agent: agent, project: a, unavailable: "no account") { _ in
                preconditionFailure("ran without its account")
            }
        }
        let started = Session(
            id: UUID(), agent: agent, project: a,
            preference: LaunchPreference(model: "m", effort: "high"), chat: chat("c1"))
        let other = Self.unstarted(in: a)
        let terminals = (0..<2).map { _ in SideTab(in: a) }
        [started, other].forEach(store.add)
        terminals.forEach(started.add)
        started.select(terminals[0])
        store.select(started)
        started.chatDraft = "half-written"
        store.save()
        let (saved, drafts, aside) = SessionStore(folder: folder).load()
        precondition(
            aside.isEmpty
                && saved.projects == [.init(path: b.path), .init(path: a.path, front: started.id)])
        precondition(
            saved.tabs(with: drafts) == [started.saved, other.saved]
                && saved.selectedProject == a.path)
        precondition(drafts == [SavedDraft(tab: started.saved, text: "half-written")])
        precondition(!read("sessions.json")!.contains("half-written"))
        precondition(
            started.saved.side == terminals.map(\.saved)
                && started.saved.sideFront == terminals[0].id && other.saved.side == nil)

        // The fields that versions from before this file format read.
        let old =
            try! JSONSerialization.jsonObject(with: Data(read("sessions.json")!.utf8))
            as! [String: Any]
        let entry = (old["sessions"] as! [[String: String]])
        precondition(
            entry == [
                [
                    "id": "c1", "agent": agent.rawValue, "project": a.path, "model": "m",
                    "effort": "high",
                ]
            ])
        precondition(old["version"] as? Int == 1 && old["selected"] as? String == "c1")

        // A chat without its account keeps its text and does not run.
        started.chat.restored(Loaded(items: [ChatItem(kind: .user, text: "hi")]))
        precondition(!started.chat.send("x") && !started.chat.ended && !started.usable)
        precondition(started.chat.items.map(\.text) == ["hi", "no account"])
        precondition(
            AgentID(rawValue: "removed-account").label == "removed-account" && !agent.isKnown)

        let gone = chat("c9")
        gone.restored(Loaded(missing: true))
        precondition(!gone.ended && gone.items.last?.text == "no account")

        // A file from an older version, which knows started chats only. The
        // draft finds its chat again, and an unstarted tab returns with its text.
        write(
            #"{"version":1,"selected":"c1","sessions":[{"id":"c0","agent":"codex","project":"/x"},{"id":"c1","agent":"codex","project":"/x"}]}"#,
            "sessions.json")
        let unstarted = SavedTab(id: UUID(), project: b.path, agent: agent)
        let older = SessionStore(folder: folder).load().saved
        let tabs = older.tabs(with: drafts + [SavedDraft(tab: unstarted, text: "new")])
        precondition(older.selected == "c1" && tabs.map(\.conversation) == ["c0", "c1", nil])
        precondition(tabs[1].id == started.id && tabs[2] == unstarted)

        // Closing keeps the text for reopening; removing the project does not.
        store.close(started)
        store.close(other)
        precondition(store.draftCount(in: a) == 1 && store.draftCount(in: b) == 0)
        precondition(store.takeLastClosed()?.tab == other.saved)
        precondition(store.takeLastClosed() == drafts[0] && !store.canReopen)
        store.add(Self.unstarted(in: a))
        store.close(store.selected!)
        store.remove(a)
        precondition(!store.canReopen)
        store.save()
        precondition(SessionStore(folder: folder).load().drafts.isEmpty)

        // A damaged file is renamed, unsent text with it.
        write("not json", "sessions.json")
        write("[]", "drafts.json")
        let damaged = SessionStore(folder: folder)
        let result = damaged.load()
        precondition(
            result.saved == SavedSessions() && result.aside.count == 2
                && damaged.blockedFiles.isEmpty)
        precondition(read(result.aside[0]) == "not json" && read("sessions.json") == nil)
        damaged.save()
        precondition(read(result.aside[0]) == "not json" && read("sessions.json") != nil)

        // It is not overwritten when it cannot be renamed.
        write("still not json", "sessions.json")
        try! FileManager.default.setAttributes(
            [.posixPermissions: 0o500], ofItemAtPath: folder.path)
        let stuck = SessionStore(folder: folder)
        precondition(stuck.load().aside.isEmpty && stuck.blockedFiles.count == 2)
        try! FileManager.default.setAttributes(
            [.posixPermissions: 0o700], ofItemAtPath: folder.path)
        stuck.open(a)
        stuck.add(
            Session(
                id: UUID(), agent: agent, project: a, preference: LaunchPreference(),
                chat: chat("c1")))
        stuck.selected!.chatDraft = "not saved"
        stuck.save()
        precondition(stuck.unsavedDrafts == 1 && store.unsavedDrafts == 0)
        precondition(read("sessions.json") == "still not json" && files().count == 4)

        checkFirstMessage(in: a)
    }

    final class Fake: AgentChat {
        var items: [ChatItem] = [], approvals: [ApprovalRequest] = [], turn = TurnState()
        var ended = false, sessionID: String?, answered = false
        var onResumeFailed: ((ResumeFailure) -> Void)?
        var onReturned: ((_ drafts: [Draft], _ accepted: Bool) -> Void)?
        var undelivered: [Draft] = []
        func send(_ draft: Draft) -> Bool { true }
        func interrupt() {}
        func stop() {}
        var allowed = 0
        func allow(_ request: ApprovalRequest, always: Bool, answers: [String: String]?) {
            allowed += 1
        }
        func deny(_ request: ApprovalRequest) {}
    }

    /// The mark of a chat that the app closed on, and a conversation that is gone.
    @MainActor
    static func checkStopped() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        DaysLog.fileURL = folder.appendingPathComponent("days.txt")
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let agent = AgentID(rawValue: "codex")
        let past = Date(timeIntervalSince1970: 1_000_000)
        let store = SessionStore(folder: folder)
        store.open(project)
        func tab(_ fake: Fake, stopped: Date?) -> Session {
            let chat = DeferredChat(
                restoring: "c1", agent: agent, project: project, stopped: stopped
            ) { _ in fake }
            let session = Session(
                id: UUID(), agent: agent, project: project, preference: LaunchPreference(),
                chat: chat)
            store.add(session)
            return session
        }
        func savedStop(_ session: Session) -> Date? {
            store.save()
            return SessionStore(folder: folder).load().saved.tabs!.first { $0.id == session.id }!
                .stopped
        }

        // Kept over restarts, and cleared by the next message.
        let fake = Fake()
        let session = tab(fake, stopped: past)
        let chat = session.chat
        chat.restored(Loaded(items: [ChatItem(kind: .user, text: "hi")]))
        precondition(
            chat.items.map(\.kind) == [.user, .stopped, .info]
                && chat.items[1].text.contains("while Codex was working"))
        precondition(
            store.state(of: session) == .stopped && store.urgentState(of: project) == .stopped
                && savedStop(session) == past)
        precondition(!chat.send(" ") && chat.stopped == past)
        precondition(
            chat.send("go") && chat.stopped == nil && savedStop(session) == nil
                && store.urgentState(of: project) == nil)
        precondition(chat.items.map(\.kind) == [.user, .stopped])

        // Now while it works; closing the tab is not a stop by the app.
        fake.turn.busy = true
        precondition(savedStop(session)! > past)
        store.close(session)
        precondition(store.takeLastClosed()!.tab.stopped == nil)

        // The conversation is gone when a message is sent.
        let failing = Fake()
        let lost = tab(failing, stopped: past)
        lost.chat.restored(Loaded())
        precondition(lost.chat.send("first"))
        lost.chatDraft = "newer"
        failing.ended = true
        failing.onResumeFailed!(ResumeFailure(reason: "gone", unsent: "first"))
        precondition(
            lost.chatDraft == "first\n\nnewer" && lost.chat.ended && savedStop(lost) == past)
        precondition(lost.chat.items.last!.kind == .gone && lost.chat.items.last!.text == "gone")
        precondition(!lost.chat.items.contains { $0.kind == .info })

        // Two messages before the failure keep the mark. Once the conversation
        // took a message, a later failure does not bring it back.
        for accepted in [false, true] {
            let fake = Fake()
            let chat = tab(fake, stopped: past).chat
            chat.restored(Loaded())
            precondition(chat.send("one") && chat.send("two") && chat.stopped == nil)
            fake.onResumeFailed!(
                ResumeFailure(reason: "gone", unsent: "", acceptedBefore: accepted))
            precondition(chat.stopped == (accepted ? nil : past))
        }

        // The date shows only when it was not today.
        for (date, shown) in [(past, true), (Date(), false)] {
            let chat = tab(Fake(), stopped: date).chat
            chat.restored(Loaded())
            let day = date.formatted(date: .abbreviated, time: .omitted)
            precondition(chat.items.first { $0.kind == .stopped }!.text.contains(day) == shown)
        }

        // Gone at the start. A missing folder is named instead, without the offer.
        let missing = tab(Fake(), stopped: nil).chat
        missing.restored(Loaded(missing: true))
        precondition(missing.ended && missing.items.map(\.kind) == [.gone])
        let nowhere = Project(path: "/nonexistent/a", lastOpened: nil, isFavorite: false)
        let homeless = DeferredChat(restoring: "c2", agent: agent, project: nowhere, stopped: past)
        { _ in preconditionFailure("started in a missing folder") }
        homeless.restored(Loaded(missing: true))
        precondition(
            !homeless.ended && homeless.items.last!.text == nowhere.missingText
                && !homeless.items.contains { [.gone, .info].contains($0.kind) })

        // An agent that could not be ended: no message, no offer, the text stays.
        let blocked = DeferredChat(
            restoring: "c3", agent: agent, project: project, stopped: past,
            unavailable: "still runs"
        ) { _ in
            preconditionFailure("ran beside a leftover agent")
        }
        blocked.restored(Loaded(missing: true))
        precondition(!blocked.send("x") && blocked.items.last!.text == "still runs")
        precondition(!blocked.items.contains { [.gone, .info].contains($0.kind) })

        // Messages come back while the tab goes on. The mark stays until the
        // conversation takes one.
        for accepted in [false, true] {
            let fake = Fake()
            let session = tab(fake, stopped: past)
            let chat = session.chat
            chat.restored(Loaded())
            precondition(chat.send("one") && chat.stopped == nil)
            session.chatDraft = "newer"
            fake.undelivered = ["one"]
            precondition(session.unsent == "one\n\nnewer")  // What a crash would leave.
            fake.undelivered = []
            fake.onReturned!(["one"], accepted)
            precondition(session.chatDraft == "one\n\nnewer" && session.unsent == session.chatDraft)
            precondition(
                !chat.ended && chat.stopped == (accepted ? nil : past)
                    && !chat.items.contains { $0.kind == .gone })
        }

        precondition(
            ResumeFailure.reason(in: "a warning\nNo conversation found with session ID: x\n")
                == "No conversation found with session ID: x")
        precondition(ResumeFailure.reason(in: "API Error: Connection error.") == nil)
    }

    /// A first message is unsent text until the agent answers.
    @MainActor
    static func checkFirstMessage(in project: Project) {
        let fake = Fake()
        let chat = DeferredChat(project: project) { _ in fake }
        try! chat.start("first")
        let tab = Session(
            id: UUID(), setup: ComposerModel(agent: nil, project: project), project: project,
            chat: chat)
        tab.chatDraft = "next"
        fake.sessionID = "c2"
        precondition(tab.unsent == "first\n\nnext" && tab.saved.conversation == nil)
        fake.answered = true
        precondition(tab.unsent == "next" && tab.saved.conversation == "c2")
    }

}
