import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// The parts of the self-check for images, files and mentions.
extension SessionHistory {
    static func testImage(in folder: URL, _ name: String, as type: UTType = .png) -> String {
        let url = folder.appendingPathComponent(name)
        try! testImageData(type).write(to: url)
        return url.path
    }

    static func testImageData(_ type: UTType) -> Data {
        let context = CGContext(data: nil, width: 20, height: 10, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        let data = NSMutableData(), target = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(target, context.makeImage()!, nil)
        precondition(CGImageDestinationFinalize(target))
        return data as Data
    }

    static func testFile(in folder: URL, _ name: String, _ text: String = "x") -> String {
        let url = folder.appendingPathComponent(name)
        try! FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try! Data(text.utf8).write(to: url)
        return url.path
    }

    private static func temporaryFolder() -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    private static func mode(_ path: String) -> Int { try! FileManager.default.attributesOfItem(atPath: path)[.posixPermissions] as! Int }

    /// What can be attached, what comes back, and which copies are deleted.
    @MainActor
    static func checkAttachments() {
        let files = FileManager.default, folder = temporaryFolder(), own = Attachment.folder, days = DaysLog.fileURL
        Attachment.folder = folder.appendingPathComponent("attachments")
        DaysLog.fileURL = folder.appendingPathComponent("days.txt")
        defer {
            Attachment.folder = own
            DaysLog.fileURL = days
            try? files.removeItem(at: folder)
        }
        func copies() -> Int { (try? files.contentsOfDirectory(atPath: Attachment.folder.path))?.count ?? 0 }
        func add(_ paths: String..., to list: inout [Attachment]) -> String? { Attachment.add(paths.map { .file(URL(fileURLWithPath: $0)) }, to: &list) }

        // Once each, by the file's own path. Difficult names stay as they are.
        let picture = testImage(in: folder, "a.png"), names = ["a b ü \"q\" * 👩🏻‍💻.txt", "-dash.txt", "x/same.txt", "y/same.txt"]
        let paths = names.map { testFile(in: folder, $0) }
        var list: [Attachment] = []
        precondition(add(picture, picture, to: &list) == nil && add(paths[0], paths[1], paths[2], paths[3], folder.path, to: &list) == nil)
        precondition(list.map(\.path) == [picture] + paths + [folder.path] && copies() == 0 && list.map(\.isImage) == [true, false, false, false, false, false])
        precondition(Attachment.labels(list) == ["a.png", names[0], names[1], "x/same.txt", "y/same.txt", folder.lastPathComponent])

        // What the agent reads, and what the chat makes of it again.
        let draft = Draft(text: " Look\n\nhere ", attachments: list)
        precondition(draft.message == "Look\n\nhere\n\nAttached files:\n" + (paths + [folder.path]).map { "- \($0)" }.joined(separator: "\n"))
        let read = Draft.read(draft.message)
        precondition(read.text == "Look\n\nhere" && read.files == [names[0], names[1], "same.txt", "same.txt", folder.lastPathComponent])
        for text in ["Attached files:\n- one", "see Attached files:\n- /x", "Attached files:\n- /x\nmore", ""] {
            precondition(Draft.read(text).text == text && Draft.read(text).files.isEmpty)
        }
        precondition(Draft.title(of: "Attached files:\n- /x/y.txt") == "y.txt")

        // What cannot be attached gives its reason, and the rest is attached.
        let empty = testFile(in: folder, "empty.png", ""), text = testFile(in: folder, "text.png"), locked = testFile(in: folder, "locked.txt")
        let large = testImage(in: folder, "large.png")
        try! files.setAttributes([.posixPermissions: 0], ofItemAtPath: locked)
        truncate(large, off_t(Attachment.imageLimit + 1))
        for (path, reason) in [(empty, "empty"), (text, "can't be read as an image"), (locked, "permission"), (large, "20 MB"), ("/nonexistent/a", "can't be found")] {
            var list: [Attachment] = []
            precondition(add(path, picture, to: &list)!.contains(reason) && list.map(\.path) == [picture])
        }
        truncate(large, off_t(Attachment.imageLimit))
        precondition(Attachment(path: large).problem == nil)
        // A file of an account is passed on without opening it.
        let secret = folder.appendingPathComponent("pipe.json").path // Opening it would block.
        mkfifo(secret, 0o600)
        precondition(Attachment(path: secret).problem == nil)

        // HEIC becomes a JPEG copy, by its content. The preview of a screenshot is kept.
        list = []
        let heic = testImage(in: folder, "photo.png", as: .heic)
        precondition(add(heic, heic, to: &list) == nil && list.count == 1 && list[0].name == "photo.jpeg" && list[0].original == heic && copies() == 1)
        precondition((try! list[0].claudeBlock()["source"] as! [String: String])["media_type"] == "image/jpeg")
        let preview = folder.appendingPathComponent("TemporaryItems")
        try! files.createDirectory(at: preview, withIntermediateDirectories: true)
        let shot = testImage(in: preview, "Shot.png")
        precondition(add(shot, to: &list) == nil)
        try! files.removeItem(atPath: shot)
        precondition(list[1].name == "Shot.png" && list[1].problem == nil)

        // The clipboard: files, then text, then an image.
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        func pasted(_ parts: [(NSPasteboard.PasteboardType, Data)]) -> [Attachment.Source] {
            let item = NSPasteboardItem()
            parts.forEach { item.setData($0.1, forType: $0.0) }
            board.clearContents()
            board.writeObjects([item])
            return Attachment.pasted(from: board)
        }
        let tiff = (NSPasteboard.PasteboardType.tiff, testImageData(.tiff)), png = (NSPasteboard.PasteboardType.png, testImageData(.png))
        func string(_ text: String) -> (NSPasteboard.PasteboardType, Data) { (.string, Data(text.utf8)) }
        precondition(pasted([string("a\tb"), tiff]).isEmpty && pasted([string("plain")]).isEmpty && pasted([string("https://a.b/c")]).isEmpty)
        for found in [pasted([tiff]), pasted([string("https://a.b/c.png"), png]), pasted([(.html, Data("<img>".utf8)), png, tiff])] {
            guard found.count == 1, case .image = found[0] else { preconditionFailure("no image") }
        }
        let copied = pasted([(.fileURL, Data(URL(fileURLWithPath: picture).absoluteString.utf8)), string("a.png"), tiff])
        guard copied.count == 1, case .file(let url) = copied[0], url.path == picture else { preconditionFailure("not the file") }

        // Three pasted images have their own names, and only the user can read them.
        list = []
        for _ in 0..<3 { precondition(Attachment.add(pasted([tiff]), to: &list) == nil) }
        precondition(list.map(\.name) == ["Pasted image.png", "Pasted image 2.png", "Pasted image 3.png"])
        precondition(mode(list[0].path) == 0o600 && mode((list[0].path as NSString).deletingLastPathComponent) == 0o700 && mode(Attachment.folder.path) == 0o700)
        // The folder cannot be written.
        let kept = Attachment.folder
        Attachment.folder = URL(fileURLWithPath: picture).appendingPathComponent("no")
        precondition(Attachment.add(pasted([tiff]), to: &list)!.contains("could not be saved") && list.count == 3)
        Attachment.folder = kept

        // Kept while a message needs them: unsent, on its way, or in a closed tab.
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false), store = SessionStore(folder: folder), controller = WorkspaceController(store: store)
        store.open(project)
        let agent = AgentID.allCases[0], fake = AttachmentFake()
        let chat = DeferredChat(restoring: "c1", agent: agent, project: project) { _ in fake }
        chat.restored(Loaded())
        let tab = Session(id: UUID(), agent: agent, project: project, preference: LaunchPreference(), chat: chat)
        store.add(tab)
        let foreign = testFile(in: Attachment.folder, "mine.txt")
        store.save()
        precondition(copies() == 1 && files.fileExists(atPath: foreign) && files.fileExists(atPath: picture)) // Left over from before.
        tab.attach(pasted([png]) + pasted([tiff]) + [.file(URL(fileURLWithPath: picture))])
        precondition(tab.hasDraft && tab.unsent.isEmpty && tab.hasUnsent && copies() == 3)
        store.save()
        precondition(copies() == 3 && store.draftCount(in: project) == 1)
        let (saved, drafts, _) = SessionStore(folder: folder).load()
        precondition(drafts.count == 1 && drafts[0].attachments == tab.chatAttachments)
        let back = controller.session(for: saved.tabs![0], in: project, text: drafts[0].text, attachments: drafts[0].attachments!)
        precondition(back.chatAttachments == tab.chatAttachments && !back.chat.started)
        let new = controller.session(for: SavedTab(id: UUID(), project: project.path, agent: agent), in: project, text: "", attachments: tab.chatAttachments)
        precondition(new.hasDraft && new.isNew && new.setup!.attachments == tab.chatAttachments && !new.setup!.needsMessage)
        // Removed, and only this one.
        let first = tab.chatAttachments.removeFirst()
        store.save()
        precondition(copies() == 2 && !files.fileExists(atPath: first.path))
        // Not sent while something is missing.
        tab.chatAttachments.append(Attachment(path: "/nonexistent/gone.txt"))
        let whole = Draft(text: "go", attachments: tab.chatAttachments)
        precondition(!chat.send(whole) && !chat.started && chat.items.last!.text == "“gone.txt” can't be found.")
        tab.chatAttachments.removeLast()
        // On its way, then taken.
        let sent = Draft(text: "go", attachments: tab.chatAttachments)
        precondition(chat.send(sent))
        tab.chatAttachments = []
        fake.undelivered = [sent]
        store.save()
        precondition(copies() == 2)
        fake.onReturned!([sent], true)
        fake.undelivered = []
        precondition(tab.chatDraft == "go" && tab.chatAttachments == sent.attachments)
        store.close(tab)
        store.save()
        precondition(copies() == 2 && store.draftCount(in: project) == 1)
        let closed = store.takeLastClosed()!
        precondition(closed.text == "go" && closed.attachments == sent.attachments)
        store.add(controller.session(for: closed.tab, in: project, text: closed.text, attachments: closed.attachments!))
        store.close(store.selected!)
        store.saveForQuit()
        precondition(copies() == 1 && files.fileExists(atPath: foreign) && files.fileExists(atPath: picture))
        // Removing a project gives them up too.
        store.add(controller.session(for: closed.tab, in: project, text: "", attachments: []))
        store.selected!.attach(pasted([png]))
        store.save()
        precondition(copies() == 2)
        store.remove(project)
        store.save()
        precondition(copies() == 1)

        // Unsent text of an older version, and a file that cannot be read.
        try! Data(#"[{"tab":{"id":"\#(UUID().uuidString)","project":"/x"},"text":"old"}]"#.utf8).write(to: folder.appendingPathComponent("drafts.json"))
        let older = SessionStore(folder: folder).load().drafts
        precondition(older.map(\.text) == ["old"] && older[0].attachments == nil)
        list = []
        precondition(Attachment.add(pasted([png]), to: &list) == nil)
        try! Data("damaged".utf8).write(to: folder.appendingPathComponent("drafts.json"))
        let damaged = SessionStore(folder: folder)
        precondition(!damaged.load().aside.isEmpty)
        damaged.save()
        precondition(copies() == 2)

        // Saved conversations name what a message held.
        let claude = parseClaude(Data("""
        {"type":"user","message":{"content":[{"type":"text","text":"Look\\n\\nAttached files:\\n- /x/a b.txt"},{"type":"image","source":{}}]}}
        {"type":"user","isMeta":true,"message":{"content":[{"type":"text","text":"[Image: source: /x/1.png]"}]}}
        {"type":"user","message":{"content":[{"type":"image","source":{}},{"type":"text","text":"[Image: source: /x/2.png]"}]}}
        """.utf8))
        precondition(claude.items.map(\.text) == ["Look", ""] && claude.items.map(\.attachments) == [["Image", "a b.txt"], ["Image"]] && claude.name == "Look")
        let codex = parseCodex(["preview": "", "turns": [["items": [
            ["type": "userMessage", "content": [["type": "text", "text": "Look\n\nAttached files:\n- /x/a.txt"], ["type": "localImage", "path": "/x/b.png"]]],
            ["type": "userMessage", "content": [["type": "localImage", "path": "/x/c.png"]]]]]]])
        precondition(codex.items.map(\.text) == ["Look", ""] && codex.items.map(\.attachments) == [["b.png", "a.txt"], ["c.png"]])
        // ↑ brings back text only.
        fake.items = claude.items
        precondition(tab.recall(earlier: true) == .moveCursor)
        tab.chatDraft = ""
        tab.chatAttachments = []
        precondition(tab.recall(earlier: true) == .show("Look") && tab.recall(earlier: true) == .stay && tab.chatAttachments.isEmpty)
    }

    private final class AttachmentFake: AgentChat {
        var items: [ChatItem] = [], approvals: [ApprovalRequest] = [], turn = TurnState()
        var ended = false, sessionID: String?, answered = false
        var onResumeFailed: ((ResumeFailure) -> Void)?
        var onReturned: ((_ drafts: [Draft], _ accepted: Bool) -> Void)?
        var undelivered: [Draft] = []
        func send(_ draft: Draft) -> Bool { true }
        func interrupt() {}
        func stop() {}
        func allow(_ request: ApprovalRequest, always: Bool, answers: [String: String]?) {}
        func deny(_ request: ApprovalRequest) {}
    }

    /// Images to a stub of Claude: taken, refused, and without the program.
    @MainActor
    static func checkClaudeImages(in folder: URL, stub: (String) -> Void, wait: (() -> Bool) -> Void) {
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false), agent = AgentID.allCases[0], days = DaysLog.fileURL
        DaysLog.fileURL = folder.appendingPathComponent("days.txt")
        defer { DaysLog.fileURL = days }
        let log = folder.appendingPathComponent("claude-log")
        let image = Attachment(path: testImage(in: folder, "c.png")), file = Attachment(path: testFile(in: folder, "c d.txt"))
        /// Answers each message with the lines.
        func start(_ draft: Draft, _ lines: [String]) -> Session {
            try? FileManager.default.removeItem(at: log)
            stub("while IFS= read -r line; do printf '%s\\n' \"$line\" >> '\(log.path)'; case $line in *'\"role\":\"user\"'*)\n"
                 + lines.map { "echo '\($0)'" }.joined(separator: "\n") + "\n;; esac; done")
            let chat = DeferredChat(project: project) { try ClaudeChat(agent: agent, directory: folder.path, arguments: [], prompt: $0, tab: UUID()) }
            let session = Session(id: UUID(), agent: agent, project: project, preference: LaunchPreference(), chat: chat)
            precondition(chat.send(draft))
            return session
        }
        func received() -> [Any] {
            ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n")
                .compactMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any] }
                .compactMap { ($0["message"] as? [String: Any])?["content"] }
        }
        let begin = #"{"type":"system","subtype":"init","session_id":"s"}"#, answer = #"{"type":"stream_event","event":{"type":"message_start","message":{"id":"m"}}}"#
        let draft = Draft(text: "look", attachments: [image, file])

        var tab = start(draft, [begin, answer, #"{"type":"result"}"#])
        precondition(tab.unsentAttachments == [image, file] && tab.title == "look")
        wait { !tab.busy }
        precondition(tab.unsentAttachments.isEmpty && tab.chatAttachments.isEmpty && tab.chat.items.map(\.attachments) == [["c.png", "c d.txt"]])
        let data = try! Data(contentsOf: URL(fileURLWithPath: image.path)).base64EncodedString()
        let source: NSDictionary = ["type": "image", "source": ["type": "base64", "media_type": "image/png", "data": data]]
        precondition(received()[0] as! [NSDictionary] == [["type": "text", "text": "look\n\nAttached files:\n- \(file.path)"], source])
        precondition(tab.chat.send(Draft(text: "", attachments: [image])))
        wait { received().count == 2 && !tab.busy }
        precondition(received()[1] as! [NSDictionary] == [source])
        tab.stop()

        tab = start(draft, [begin, #"{"type":"result","is_error":true,"result":"bad image"}"#])
        wait { !tab.busy }
        precondition(tab.chatDraft == "look" && tab.chatAttachments == [image, file] && tab.chat.items.map(\.text) == ["bad image"] && !tab.chat.ended)
        tab.stop()

        // Sent while Claude works, and taken into that turn: nothing opens another. It fails with the turn.
        for failed in [false, true] {
            stub("read -r _; read -r _; echo '\(begin)'; read -r _; echo '{\"type\":\"result\",\"is_error\":\(failed),\"result\":\"bad image\"}'; cat >/dev/null")
            let chat = DeferredChat(project: project) { try ClaudeChat(agent: agent, directory: folder.path, arguments: [], prompt: $0, tab: UUID()) }
            tab = Session(id: UUID(), agent: agent, project: project, preference: LaunchPreference(), chat: chat)
            precondition(chat.send("one"))
            wait { chat.sessionID != nil }
            precondition(chat.send(draft) && tab.unsentAttachments == [image, file])
            wait { !tab.busy }
            precondition(tab.unsentAttachments == [image, file] && tab.chatAttachments.isEmpty)
            wait { chat.undelivered.isEmpty }
            precondition(tab.chatAttachments == (failed ? [image, file] : []) && tab.chatDraft == (failed ? "look" : ""))
            tab.stop()
        }

        // Without the program, a new tab is a new chat again, and a restored one can try again.
        stub("echo 'command not found: claude' >&2; exit 127")
        let setup = ComposerModel(agent: agent, project: project)
        var chat = DeferredChat(project: project) { try ClaudeChat(agent: agent, directory: folder.path, arguments: [], prompt: $0, tab: UUID()) }
        tab = Session(id: UUID(), setup: setup, project: project, chat: chat)
        try! chat.start(draft)
        tab.chatDraft = "typed since"
        wait { !chat.started }
        precondition(tab.chatDraft.isEmpty && setup.errorMessage == "command not found: claude" && setup.prompt == "look\n\ntyped since" && setup.attachments == [image, file] && tab.isNew && tab.hasDraft)
        chat = DeferredChat(restoring: "c1", agent: agent, project: project) {
            try ClaudeChat(agent: agent, directory: folder.path, arguments: [], prompt: $0, tab: UUID(), resuming: "c1")
        }
        chat.restored(Loaded())
        tab = Session(id: UUID(), agent: agent, project: project, preference: LaunchPreference(), chat: chat)
        precondition(chat.send(draft))
        wait { !chat.started }
        precondition(!chat.ended && tab.chatDraft == "look" && tab.chatAttachments == [image, file] && chat.items.last!.text == "command not found: claude")
        // The process does not start at all.
        chat = DeferredChat(restoring: "c1", agent: agent, project: project) {
            try ClaudeChat(agent: agent, directory: "/nonexistent", arguments: [], prompt: $0, tab: UUID(), resuming: "c1")
        }
        chat.restored(Loaded())
        tab = Session(id: UUID(), agent: agent, project: project, preference: LaunchPreference(), chat: chat)
        precondition(chat.send(draft))
        wait { !chat.started }
        precondition(tab.chatDraft == "look" && tab.chatAttachments == [image, file] && chat.items.last!.text.hasPrefix("Could not start Claude: "))
    }

    /// `@` in a message: what counts, the files of a project, and the list with its keys.
    @MainActor
    static func checkMentions() {
        func query(_ text: String, at cursor: Int? = nil) -> String? { Mention(in: text, cursor: cursor ?? (text as NSString).length)?.query }
        precondition(query("@") == "" && query("see @src/a") == "src/a" && query("(@a") == "a" && query("👩🏻‍💻\n@ü") == "ü" && query("@\"a b") == "a b")
        precondition(["a@b.c", "x@y", "@a b", "@\"a b\" ", "@\"a b\"", "a", ""].allSatisfy { query($0) == nil })
        precondition(query("see @src here", at: 8) == "src" && Mention(in: "see @src here", cursor: 8)!.range == NSRange(location: 4, length: 4))
        precondition(query("(see @a).", at: 7) == "a" && query("@src/Session.swift x", at: 8) == nil && query("@\"a b\"", at: 4) == nil)
        precondition(query(String(repeating: "x ", count: 1000) + "@a") == "a")

        let folder = temporaryFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        func wait<T: Sendable>(_ body: @escaping @Sendable () async -> T) -> T {
            nonisolated(unsafe) var result: T?
            Task { @MainActor in result = await body() }
            let end = Date().addingTimeInterval(20)
            while result == nil { precondition(Date() < end, "timed out"); RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01)) }
            return result!
        }
        func git(_ arguments: String...) {
            let output = wait { try? await ProcessRunner.run("/usr/bin/env", ["git", "-C", folder.path, "-c", "user.name=x", "-c", "user.email=x", "-c", "commit.gpgsign=false"] + arguments) }
            precondition(output?.status == 0, output?.stderr ?? "no git")
        }
        for name in ["src/Session.swift", "src/session/other.txt", "node_modules/session.js", ".hidden/session", "gone.txt", "my notes.txt", "Straße Übung.md"] { _ = testFile(in: folder, name) }
        let path = folder.path
        // Without Git: no hidden files.
        precondition(wait { await ProjectFiles.list(path) }.map(Set.init) == ["src/Session.swift", "src/session/other.txt", "node_modules/session.js", "gone.txt", "my notes.txt", "Straße Übung.md"])
        // With Git: nothing ignored or deleted, but what is new.
        _ = testFile(in: folder, ".gitignore", "node_modules\n.hidden\n")
        git("init", "-q"); git("add", "."); git("commit", "-qm", "x")
        try! FileManager.default.removeItem(at: folder.appendingPathComponent("gone.txt"))
        _ = testFile(in: folder, "new session.txt")
        precondition(Set(wait { await ProjectFiles.list(path) }!) == [".gitignore", "src/Session.swift", "src/session/other.txt", "my notes.txt", "Straße Übung.md", "new session.txt"])
        // Best first: the start of the name, inside the name, then the folder.
        func find(_ text: String) -> [String] { wait { await ProjectFiles.shared.matches(text, in: path) } }
        precondition(find("a").isEmpty)
        wait { await ProjectFiles.shared.refresh(path) }
        precondition(find("SESS") == ["src/Session.swift", "new session.txt", "src/session/other.txt"])
        precondition(find("übung") == ["Straße Übung.md"] && find("U\u{308}bung") == ["Straße Übung.md"] && find("src/s").count == 2 && find("zzz").isEmpty && find("").count == 6)

        // The list in a chat, with keys as the window gets them.
        let project = Project(path: path, lastOpened: nil, isFavorite: false), agent = AgentID.allCases[0], fake = AttachmentFake()
        let chat = DeferredChat(restoring: "c1", agent: agent, project: project) { _ in fake }
        chat.restored(Loaded())
        let session = Session(id: UUID(), agent: agent, project: project, preference: LaunchPreference(), chat: chat)
        struct Host: View {
            let session: Session
            var enabled = true
            var body: some View {
                ChatView(chat: session.chat, agent: session.agent, directory: session.project.path, draft: Bindable(session).chatDraft,
                         attachments: Bindable(session).chatAttachments, skills: Bindable(session).chatSkills, suggestion: Bindable(session).suggestion, recalled: session.recalled != nil,
                         onArrow: session.recall, onAttach: session.attach, onNewChat: {})
                    .disabled(!enabled)
            }
        }
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 500), styleMask: .titled, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: Host(session: session))
        window.contentView = host
        defer { window.close() }
        func settle(_ time: TimeInterval = 0.05) { RunLoop.main.run(until: .now + time) }
        for _ in 0..<100 where !(window.firstResponder is PromptTextView) { settle() }
        let field = window.firstResponder as! PromptTextView
        func type(_ text: String) { field.insertText(text, replacementRange: field.selectedRange()); settle(0.4) }
        /// Through the app, because the list watches its events. The app passes on what the list leaves only to
        /// the key window, which this one is not.
        func press(_ code: UInt16, _ text: String, listOpen: Bool = true) {
            let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                                         context: nil, characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: code)!
            NSApplication.shared.sendEvent(event)
            if !listOpen { window.sendEvent(event) }
            settle()
        }
        field.string = ""
        type("see  please")
        field.setSelectedRange(NSRange(location: 4, length: 0))
        type("@sess")
        press(125, "\u{F701}")
        press(36, "\r")
        precondition(session.chatDraft == "see @\"new session.txt\" please" && !chat.started, session.chatDraft)
        precondition(field.selectedRange() == NSRange(location: 23, length: 0))
        field.selectAll(nil)
        type("@sess")
        press(48, "\t")
        precondition(session.chatDraft == "@src/Session.swift " && field.selectedRange().location == 19)
        field.selectAll(nil)
        type("@sess")
        // Another field has the keys.
        window.makeFirstResponder(nil)
        press(36, "\r")
        precondition(session.chatDraft == "@sess")
        window.makeFirstResponder(field)
        field.setSelectedRange(NSRange(location: 5, length: 0))
        settle(0.4)
        press(53, "\u{1B}")
        precondition(session.chatDraft == "@sess" && !chat.started)
        press(36, "\r", listOpen: false)
        precondition(session.chatDraft.isEmpty && chat.started)

        // Paste through the text view, which would turn it off for an image.
        let own = Attachment.folder
        Attachment.folder = folder.appendingPathComponent("attachments")
        defer { Attachment.folder = own }
        field.clipboard = NSPasteboard.withUniqueName()
        defer { field.clipboard.releaseGlobally() }
        field.clipboard.clearContents()
        field.clipboard.setData(testImageData(.tiff), forType: .tiff)
        type("text")
        let item = NSMenuItem(title: "", action: #selector(NSText.paste(_:)), keyEquivalent: "")
        precondition(field.validateUserInterfaceItem(item) && field.validateMenuItem(item))
        let height = field.enclosingScrollView!.convert(NSPoint.zero, to: nil).y
        field.paste(nil)
        settle()
        precondition(session.chatDraft == "text" && session.chatAttachments.map(\.name) == ["Pasted image.png"])
        // Many attachments with long names leave the text in view.
        let long = String(repeating: "long ", count: 30)
        session.attach((0..<20).map { .file(URL(fileURLWithPath: testFile(in: folder, "\($0) \(long).txt"))) })
        for _ in 0..<5 { settle() }
        let frame = field.convert(field.bounds, to: nil)
        precondition(session.chatAttachments.count == 21 && abs(frame.minY - height) < 30 && frame.minY > 0 && frame.maxX < 600)
        // A hidden tab takes no drops.
        precondition(field.registeredDraggedTypes.contains(.fileURL))
        host.rootView.enabled = false
        for _ in 0..<5 { settle() }
        precondition(field.registeredDraggedTypes.isEmpty)
    }
}
