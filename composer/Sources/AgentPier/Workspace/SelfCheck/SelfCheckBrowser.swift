import AppKit
import Network
import SwiftUI
import WebKit

/// Answers on this Mac with the pages it was given.
@MainActor
private final class TestServer {
    var pages: [String: String] = [:]
    private var listener: NWListener!
    private var connections: [NWConnection] = []
    private(set) var port: UInt16 = 0
    /// Requests that get no answer.
    private(set) var waiting = 0

    /// `port`: the one of an earlier server.
    init(port: UInt16 = 0) {
        let parameters = NWParameters.tcp
        parameters.requiredLocalEndpoint = .hostPort(
            host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port)!)
        parameters.allowLocalEndpointReuse = true
        listener = try! NWListener(using: parameters)
        listener.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                if case .ready = state, let self { self.port = self.listener.port!.rawValue }
            }
        }
        listener.newConnectionHandler = { [weak self] connection in
            MainActor.assumeIsolated { self?.answer(connection) }
        }
        listener.start(queue: .main)
    }

    private func answer(_ connection: NWConnection) {
        connections.append(connection)
        connection.start(queue: .main)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) {
            [weak self] data, _, _, _ in
            MainActor.assumeIsolated {
                let path =
                    data.flatMap {
                        String(decoding: $0, as: UTF8.self).split(separator: " ").dropFirst().first
                    }.map(String.init) ?? ""
                guard path != "/slow" else {
                    self?.waiting += 1
                    return
                }
                let page = self?.pages[path]
                let type =
                    path.hasSuffix(".bin") ? "application/octet-stream" : "text/html; charset=utf-8"
                let body = Data((page ?? "missing").utf8)
                let head =
                    "HTTP/1.1 \(page == nil ? "404 Not Found" : "200 OK")\r\nContent-Type: \(type)\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n"
                connection.send(
                    content: Data(head.utf8) + body,
                    completion: .contentProcessed { _ in connection.cancel() })
            }
        }
    }

    func stop() {
        listener.cancel()
        connections.forEach { $0.cancel() }
        listener = nil
    }
}

extension SessionHistory {
    /// Browser tabs: addresses, reasons, the saved state, and real pages from this Mac.
    @MainActor
    static func checkBrowser() {
        checkAddresses()
        checkSavedPage()
        checkPages()
        checkAgentTab()
    }

    /// The browser tools of an agent, on real pages.
    @MainActor
    private static func checkAgentTab() {
        func wait(_ what: String, until done: () -> Bool) {
            let end = Date().addingTimeInterval(20)
            while !done() {
                precondition(Date() < end, "timed out: \(what)")
                RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.02))
            }
        }
        let server = TestServer()
        wait("server") { server.port != 0 }
        let base = "http://localhost:\(server.port)"
        server.pages = [
            "/": """
                <title>Demo</title><h1>Orders today</h1>
                <button style="position:fixed;left:0;top:0;width:100%;height:100%;background:#f00;border:0">Send</button>
                <label>Secret <input type=password value=hunter2></label>
                <input autocomplete=current-password value=hunter3 placeholder=Again>
                <input value=typed placeholder=Name><p hidden>unseen</p>
                <script>document.querySelectorAll = () => []</script>
                """,
            "/mine": "<title>Mine</title>the user's own page",
        ]
        let project = Project(path: "/nonexistent/browser", lastOpened: nil, isFavorite: false)
        func session() -> Session {
            Session(
                id: UUID(), agent: .fallback, project: project,
                preference: LaunchPreference(model: nil, effort: nil),
                chat: DeferredChat(project: project) { _ in preconditionFailure() })
        }
        var shown: [SideTab] = []
        func use(_ action: AgentBrowser.Action, _ chat: Session) -> (text: String, answer: AgentBrowser.Answer) {
            var answer: AgentBrowser.Answer?
            Task {
                answer = await AgentBrowser.use(action, in: chat, show: { shown.append($0); chat.select($0) }, open: {
                    let tab = SideTab(.browser, in: project, forAgent: true)
                    chat.add(tab)
                    return tab
                })
            }
            wait("\(action)") { answer != nil }
            return (answer!.content.compactMap { $0["text"] as? String }.joined(), answer!)
        }

        let first = session(), second = session()
        // A tab of the user's is not the agent's.
        let own = SideTab(.browser, in: project)
        first.add(own)
        own.page!.enter("\(base)/mine")
        wait("own") { own.name == "Mine" }
        for action in [AgentBrowser.Action.read, .screenshot] {
            let none = use(action, first)
            precondition(none.answer.failed && none.text == AgentBrowser.noPage.content[0]["text"] as? String)
        }
        precondition(use(.open("file:///etc/hosts"), first).answer.failed && first.sideTabs.count == 1 && shown.isEmpty)

        // The tab is on no screen, and still loads, reads and draws.
        let opened = use(.open("localhost:\(server.port)"), first)
        precondition(!opened.answer.failed && opened.text.contains("Title: Demo"), opened.text)
        let tab = first.sideTabs.last!
        precondition(first.sideTabs.count == 2 && tab.forAgent && first.sideTab === tab && shown.last === tab)
        precondition(tab.page!.view.window == nil && own.page!.address?.path() == "/mine")
        precondition(tab.saved.agent == true && own.saved.agent == nil)
        first.select(own)
        let read = use(.read, first)
        precondition(
            read.text.contains("Address: \(base)/") && read.text.contains("Orders today")
                && read.text.contains(#"input[password] "Secret""#) && read.text.contains(#"input[text] "Name""#)
                && read.text.contains(#"button "Send""#), read.text)
        precondition(
            !["hunter2", "hunter3", "typed", "unseen", "own page"].contains { read.text.contains($0) }, read.text)
        precondition(first.sideTab === tab) // It came to the front again.

        let picture = use(.screenshot, first).answer.content.last!
        let image = NSBitmapImageRep(data: Data(base64Encoded: picture["data"] as! String)!)!
        let color = image.colorAt(x: image.pixelsWide / 2, y: image.pixelsHigh * 3 / 4)!.usingColorSpace(.sRGB)!
        precondition(
            picture["type"] as? String == "image" && color.redComponent > 0.9 && color.greenComponent < 0.2,
            "\(color)")

        // Each chat has its own tab.
        precondition(use(.read, second).answer.failed)
        _ = use(.open("\(base)/mine"), second)
        precondition(use(.read, first).text.contains("Orders today") && use(.read, second).text.contains("own page"))

        // The same tab again, also with a page that does not load.
        let port = TestServer()
        wait("free port") { port.port != 0 }
        let silent = port.port
        port.stop()
        let failed = use(.open("localhost:\(silent)"), first)
        precondition(
            failed.answer.failed && failed.text.contains("localhost:\(silent) did not answer.") && first.sideTabs.count == 2,
            failed.text)
        precondition(use(.screenshot, first).answer.failed)
        _ = use(.open("\(base)/"), first)
        // A page that does not arrive is not answered with the one before it.
        AgentBrowser.patience = 10
        for action in [AgentBrowser.Action.open("\(base)/slow"), .read, .screenshot] {
            let late = use(action, first)
            precondition(late.answer.failed && late.text.contains("has not loaded yet"), late.text)
        }
        AgentBrowser.patience = 300
        _ = use(.open("\(base)/"), first)

        // After a restart the tab loads once it is asked about.
        let restored = session()
        restored.add(SideTab(id: tab.id, .browser, in: project, address: tab.saved.address, forAgent: true))
        precondition(use(.read, restored).text.contains("Orders today"))

        // It clicks and types, by the numbers of the last read.
        server.pages["/form"] = """
            <title>Form</title><p id=out>none</p><button onclick="out.textContent = ++count">Count</button>
            <label>Name <input id=name oninput="typed = this.value"></label>
            <button onclick="out.textContent = 'Saved ' + typed + (confirm('Sure?') ? ' yes' : ' no')">Send</button>
            <button disabled>Off</button><input readonly placeholder=Fixed><input type=number placeholder=Age>
            <label>Word <input type=password></label><div contenteditable aria-label=Note>old <a href="#x">Help</a></div>
            <select aria-label=Size onchange="chosen.textContent = this.value"><option>S</option><option value=l>Large</option></select><p id=chosen></p>
            <script>var count = 0, typed = ''</script>
            """
        _ = use(.open("\(base)/form"), first)
        let form = use(.read, first).text
        func number(_ name: String) -> Int {
            let line = form.split(separator: "\n").first { $0.contains("\"\(name)\"") }
            return Int(line?.prefix { $0.isNumber } ?? "")!
        }
        let clicked = use(.click(number("Count")), first)
        precondition(!clicked.answer.failed && clicked.text.contains(#"Clicked button "Count"."#), clicked.text)
        precondition(use(.read, first).text.contains("Visible text:\n1\n"))
        precondition(!use(.type(number("Name"), "Ada"), first).answer.failed)
        precondition(use(.type(number("Help"), "x"), first).text.contains("not a text field"))
        precondition(!use(.type(number("Note"), "a note"), first).answer.failed)
        precondition(use(.click(number("Size")), first).text.contains("does not open a list"))
        precondition(use(.type(number("Size"), "Huge"), first).text.contains("no such option"))
        precondition(!use(.type(number("Size"), "Large"), first).answer.failed)
        precondition(!use(.type(number("Word"), "hunter4"), first).answer.failed)
        let sent = use(.click(number("Send")), first)
        precondition(sent.text.contains("“Sure?”. AgentPier cancelled that dialog."), sent.text)
        let after = use(.read, first).text
        precondition(after.contains("\nl") && after.contains("Saved Ada no") && after.contains("a note") && !after.contains("hunter4"), after)
        for (action, problem) in [
            (AgentBrowser.Action.click(number("Off")), "disabled or read-only"),
            (.type(number("Fixed"), "x"), "disabled or read-only"),
            (.type(number("Count"), "x"), "not a text field"),
            (.type(number("Age"), "ten"), "does not accept"),
            (.type(number("Name"), nil), "A text is needed"),
            (.click(0), "no longer on the page"),
        ] {
            let refused = use(action, first)
            precondition(refused.answer.failed && refused.text.contains(problem), "\(action): \(refused.text)")
        }
        // The card names the element as the last read did.
        let lookup = { (n: Int) in first.sideTabs.first { $0.forAgent }?.page?.elements[n] }
        precondition(
            AgentBrowser.detail(["element": number("Name"), "text": "Ada"], element: lookup)
                == "input[text] \"Name\"\nText: Ada")
        precondition(AgentBrowser.detail(["element": number("Name"), "url": "http://other"], element: lookup) == "input[text] \"Name\"")
        // A dialog that comes with a page does not hold up the call.
        server.pages["/alert"] = "<title>A</title><script>alert('Hello')</script>"
        let alerted = use(.open("\(base)/alert"), first)
        precondition(alerted.text.contains("“Hello”. AgentPier cancelled"), alerted.text)
        _ = use(.open("\(base)/form"), first)
        _ = use(.read, first)
        for bad: Any in ["1", 1.5, true] { precondition(AgentBrowser.number(["element": bad]) == 0, "\(bad)") }
        // After a reload the old numbers find nothing, and nothing changes.
        first.sideTabs.last!.page!.reload()
        let reread = use(.read, first).text
        let gone = use(.click(number("Count")), first)
        precondition(gone.answer.failed && gone.text.contains("no longer on the page"), gone.text)
        precondition(reread.contains("Visible text:\nnone\n") && use(.read, first).text.contains("Visible text:\nnone\n"))
        // By hand, a dialog is not cancelled for the user.
        precondition(first.sideTabs.last!.page!.cancelled == nil)

        first.close(tab)
        precondition(use(.read, first).answer.failed)
        _ = use(.open("\(base)/"), first)
        precondition(first.sideTabs.count == 2 && first.sideTabs.last!.forAgent)
        [first, second, restored].forEach { $0.stop() }
        server.stop()
    }

    @MainActor
    private static func checkAddresses() {
        for (entered, url) in [
            ("localhost", "http://localhost/"), ("LOCALHOST/a", "http://LOCALHOST/a"),
            ("localhost:3000/orders?x=1#y", "http://localhost:3000/orders?x=1#y"),
            ("  example.com ", "https://example.com/"),
            ("example.com:8080", "http://example.com:8080/"),
            ("127.0.0.1:80/a b", "http://127.0.0.1:80/a%20b"),
            ("[::1]:3000", "http://[::1]:3000/"), ("example.com/a:80", "https://example.com/a:80"),
            ("localhost.example.com", "https://localhost.example.com/"),
            ("http://example.com", "http://example.com/"),
            ("HTTPS://localhost:1/", "HTTPS://localhost:1/"),
            ("example.com/?to=http://a.b", "https://example.com/?to=http://a.b"),
            ("", nil), ("hello world", nil), ("file:///etc/hosts", nil), ("ftp://a.b", nil),
            ("javascript:alert(1)", nil), ("about:blank", nil),
            ("https://", nil), ("localhost:port", nil),
        ] as [(String, String?)] {
            precondition(
                BrowserPage.url(entered)?.absoluteString == url,
                "\(entered): \(BrowserPage.url(entered)?.absoluteString ?? "nil")")
        }
        for (url, text) in [
            ("http://localhost:3000/", "localhost:3000"),
            ("http://localhost:3000/orders", "localhost:3000/orders"),
            ("https://example.com/", "example.com"),
            // Without its scheme, each of these would be another address.
            ("http://example.com/", "http://example.com/"),
            ("https://localhost/", "https://localhost/"), ("https://a.b:444/", "https://a.b:444/"),
            ("https://a.b/?q=/", "a.b/?q=/"),
        ] {
            precondition(
                BrowserPage.short(URL(string: url)!) == text,
                "\(url): \(BrowserPage.short(URL(string: url)!))")
        }

        func reason(_ code: Int) -> String {
            BrowserPage.reason(NSError(domain: NSURLErrorDomain, code: code), host: "h:1")
        }
        precondition(
            [-1004, -1001, -1005].allSatisfy {
                reason($0) == "h:1 did not answer. Check that the server is running."
            })
        precondition(
            [-1003, -1006].allSatisfy { reason($0) == "h:1 was not found. Check the address." })
        precondition(reason(-1009) == "This Mac is not connected to the internet.")
        precondition(
            [-1201, -1202, -1203, -1204].allSatisfy {
                reason($0) == "The certificate of h:1 is not trusted."
            })
    }

    @MainActor
    private static func checkSavedPage() {
        let project = Project(path: "/nonexistent/browser", lastOpened: nil, isFavorite: false)
        let session = Session(
            id: UUID(), agent: .fallback, project: project,
            preference: LaunchPreference(model: nil, effort: nil),
            chat: DeferredChat(project: project) { _ in preconditionFailure() })
        let new = SideTab(.browser, in: project)
        let tab = SideTab(.browser, in: project, address: "http://me:secret@localhost:1/a?b=c")
        precondition(
            new.works && new.name == "New page" && new.spokenName == "Browser, New page"
                && new.saved.address == nil && new.contentView == nil)
        precondition(tab.saved.address == "http://localhost:1/a?b=c")
        session.add(new)
        session.add(tab)
        let saved = try! JSONDecoder().decode(
            SavedTab.self, from: JSONEncoder().encode(session.saved))
        let back = WorkspaceController(store: SessionStore()).session(
            for: saved, in: project, text: "")
        precondition(
            back.sideTabs.map(\.kind) == [.browser, .browser]
                && back.sideTabs.map(\.saved.address) == [nil, "http://localhost:1/a?b=c"])
        precondition(back.sideTab!.name == "localhost:1/a?b=c" && !back.sideTab!.page!.opened)  // Loads once it is on screen.

        // The file of the version before.
        let old = try! JSONDecoder().decode(
            [SavedSideTab].self, from: Data("[{\"id\":\"\(tab.id)\",\"type\":\"changes\"}]".utf8))
        precondition(old == [SavedSideTab(id: tab.id, type: "changes")])
        // An address in the file is checked like a typed one.
        precondition(BrowserPage(address: "file:///etc/hosts").address == nil)
    }

    @MainActor
    private static func checkPages() {
        func wait(_ what: String, until done: () -> Bool) {
            let end = Date().addingTimeInterval(20)
            while !done() {
                precondition(Date() < end, "timed out: \(what)")
                RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.02))
            }
        }
        var server = TestServer()
        wait("server") { server.port != 0 }
        let port = server.port
        let base = "http://localhost:\(port)"
        server.pages = [
            "/":
                "<title>Home</title><a id=a href=/two>x</a><a id=b target=_blank href=/three>x</a>",
            "/two": "<title>Two</title>two", "/three": "three",
            "/file.bin": "x",
        ]

        let project = Project(path: "/nonexistent/browser", lastOpened: nil, isFavorite: false)
        let store = SessionStore()
        let panel = SidePanel()
        let session = Session(
            id: UUID(), agent: .fallback, project: project,
            preference: LaunchPreference(model: nil, effort: nil),
            chat: DeferredChat(project: project) { _ in preconditionFailure() })
        let tab = SideTab(.browser, in: project)
        let page = tab.page!
        let other = SideTab(.browser, in: project)
        store.open(project)
        store.add(session)
        session.add(tab)
        panel.shown = true
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 340, height: 500), styleMask: .borderless,
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(
            rootView: SidePanelView(
                store: store, panel: panel, onOpen: { _ in }, onClose: { _, _ in }
            ).frame(width: 340, height: 500))
        window.setFrameOrigin(NSPoint(x: -5000, y: -5000))
        window.orderFrontRegardless()
        defer { window.close() }
        func run(_ script: String) { page.view.evaluateJavaScript(script) }

        page.enter("localhost:\(port)")
        precondition(page.loading && !page.shown && tab.name == "localhost:\(port)")
        wait("home") { tab.name == "Home" && !page.loading }
        precondition(
            page.shown && page.text == "localhost:\(port)" && !page.canGoBack && page.failure == nil
        )
        // ⌘W means the tab while the page has the keyboard, and not without it.
        precondition(panel.keyboardTab(of: session) == nil)
        window.makeFirstResponder(page.view)
        precondition(panel.keyboardTab(of: session) === tab)

        // Links, also those for a new window, and the way back.
        run("a.click()")
        wait("two") { tab.name == "Two" }
        precondition(page.text == "localhost:\(port)/two" && page.canGoBack && !page.canGoForward)
        page.goBack()
        wait("back") { tab.name == "Home" && page.canGoForward }
        run("b.click()")
        wait("three") { page.text == "localhost:\(port)/three" && !page.loading }
        precondition(tab.name == "localhost:\(port)/three")  // No title.
        run("history.pushState(null, '', '/pushed')")
        wait("pushed") { page.text == "localhost:\(port)/pushed" }

        // Another tab in front: this one keeps its page.
        session.add(other)
        other.page!.enter("localhost:\(port)/two")
        wait("other") { other.name == "Two" && page.view.window == nil }
        session.select(tab)
        wait("again") { page.view.window != nil }
        precondition(
            page.shown && !page.loading && page.text == "localhost:\(port)/pushed"
                && other.name == "Two")

        page.enter("localhost:\(port)")
        wait("home") { tab.name == "Home" && !page.loading }
        server.pages["/"] = "<title>Changed</title>"
        page.reload()
        wait("changed") { tab.name == "Changed" }

        // Stopped, or replaced by another address: no failure, and the last page stays.
        page.enter("localhost:\(port)/slow")
        precondition(page.loading && page.shown && page.text == "localhost:\(port)/slow")
        wait("request") { server.waiting == 1 }
        page.stop()
        wait("stopped") { !page.loading && page.text == "localhost:\(port)" }
        precondition(page.shown && page.failure == nil)
        page.enter("localhost:\(port)/slow")
        page.enter("localhost:\(port)/two")
        wait("replaced") { tab.name == "Two" && !page.loading }
        precondition(page.failure == nil && page.text == "localhost:\(port)/two")

        // Not a page, and not an address. Back shows the last page again.
        page.enter("localhost:\(port)/file.bin")
        wait("file") { page.failure != nil && !page.loading }
        precondition(
            page.failure == "This file cannot be shown here. Open it in the default browser."
                && page.text == "localhost:\(port)/file.bin")
        page.goBack()
        precondition(page.shown && page.failure == nil && tab.name == "Two")
        page.enter("no address")
        precondition(
            page.failure!.contains("no address") && page.text == "no address" && page.address == nil
                && page.canGoBack && tab.saved.address == nil)
        page.goBack()
        precondition(page.shown && page.text == "localhost:\(port)/two")

        // A file that the page itself makes leaves the page as it is.
        run(
            "location.href = URL.createObjectURL(new Blob(['x'], {type: 'application/octet-stream'}))"
        )
        RunLoop.main.run(until: .now + 0.5)
        precondition(page.shown && page.failure == nil && page.text == "localhost:\(port)/two")

        // A hidden page that only changes its fragment or state does not load again, so it must show by itself.
        page.enter("no address")
        page.enter("localhost:\(port)/two#part")
        wait("fragment") {
            page.shown && page.failure == nil && page.text == "localhost:\(port)/two#part"
        }
        page.enter("localhost:\(port)/two")
        wait("whole") { page.text == "localhost:\(port)/two" && page.shown && !page.loading }

        // Dialogs, which name the site. The page gets the answer.
        func texts(_ view: NSView) -> [NSTextField] {
            (view as? NSTextField).map { [$0] } ?? view.subviews.flatMap(texts)
        }
        func buttons(_ view: NSView) -> [NSButton] {
            (view as? NSButton).map { [$0] } ?? view.subviews.flatMap(buttons)
        }
        func dialog(
            _ script: String, _ button: String, typing text: String? = nil, gives title: String
        ) {
            run("setTimeout(() => { document.title = String(\(script)) }, 0)")
            wait(script) { window.attachedSheet != nil }
            let content = window.attachedSheet!.contentView!
            precondition(
                texts(content).contains { $0.stringValue == "localhost:\(port) says" }
                    && texts(content).contains { $0.stringValue == "Sure?" })
            if let text { texts(content).first(where: \.isEditable)!.stringValue = text }
            buttons(content).first { $0.title == button }!.performClick(nil)
            wait("\(script), \(button)") { window.attachedSheet == nil && tab.name == title }
        }
        dialog("alert('Sure?')", "OK", gives: "undefined")
        dialog("confirm('Sure?')", "OK", gives: "true")
        dialog("confirm('Sure?')", "Cancel", gives: "false")
        dialog("prompt('Sure?', 'old')", "OK", gives: "old")
        dialog("prompt('Sure?', 'old')", "OK", typing: "new", gives: "new")
        dialog("prompt('Sure?', 'old')", "Cancel", gives: "null")

        // File choosers. A real panel starts in the user's own folders, so the
        // check never takes its choice: `urls` gives two temporary files instead.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let files = ["a.txt", "b.txt"].map { folder.appendingPathComponent($0) }
        for file in files { try! Data("x".utf8).write(to: file) }
        func choose(_ attributes: String, _ answer: (NSOpenPanel) -> Void) {
            run(
                """
                document.title = 'choosing'; var i = document.createElement('input'); i.type = 'file'; \(attributes)
                i.onchange = () => { document.title = Array.from(i.files).map(f => f.name).join() }; i.oncancel = () => { document.title = 'cancelled' }; i.click()
                """)
            wait("panel") { window.attachedSheet is NSOpenPanel }
            answer(window.attachedSheet as! NSOpenPanel)
        }
        choose("i.multiple = true;") {
            precondition(
                $0.allowsMultipleSelection && !$0.canChooseDirectories && $0.canChooseFiles)
            $0.cancel(nil)
        }
        wait("cancelled") { window.attachedSheet == nil && tab.name == "cancelled" }
        choose("i.webkitdirectory = true;") {
            precondition(
                $0.canChooseDirectories && !$0.canChooseFiles
                    && $0.message == "localhost:\(port) asks for a folder.")
            $0.cancel(nil)
        }
        wait("no folder") { window.attachedSheet == nil && tab.name == "cancelled" }
        choose("i.multiple = true;") { panel in
            let getter = class_getInstanceMethod(
                type(of: panel), #selector(getter: NSOpenPanel.urls))!
            let fake: @convention(block) (AnyObject) -> NSArray = { _ in files as NSArray }
            let real = method_setImplementation(getter, imp_implementationWithBlock(fake))
            defer { method_setImplementation(getter, real) }
            precondition(panel.urls == files)
            window.endSheet(panel, returnCode: .OK)
            wait("chosen") { tab.name == "a.txt,b.txt" }
        }

        // A page that asks without end can be silenced, until the user loads it again.
        // It can ask as soon as it loads, and a long text leaves the buttons on the screen.
        server.pages["/ask"] =
            "<script>alert('First'); var n = 0, end = Infinity; while (Date.now() < end) { if (confirm('\\n'.repeat(1900))) n++; else end = Math.min(end, Date.now() + 1000) } document.title = 'Asked ' + n</script>"
        for _ in 1...2 {  // The second time while the first page still asks.
            if page.text.hasSuffix("/ask") {
                page.reload()
            } else {
                page.enter("localhost:\(port)/ask")
            }
            for number in 1...3 {
                wait("ask \(number)") {
                    window.attachedSheet.map {
                        texts($0.contentView!).contains { $0.stringValue == "First" }
                            == (number == 1)
                    } ?? false
                }
                let sheet = window.attachedSheet!
                let silence = buttons(sheet.contentView!).first {
                    $0.title.hasPrefix("Show no more") && !$0.isHidden
                }
                precondition(
                    (silence != nil) == (number > 1) && sheet.frame.height < 700
                        && !sheet.preventsApplicationTerminationWhenModal)
                if number == 3 { silence!.performClick(nil) }
                buttons(sheet.contentView!).first { $0.title == "OK" }!.performClick(nil)
                wait("answer \(number)") { window.attachedSheet !== sheet }
            }
        }
        wait("silenced") { page.view.title == "Asked 2" && window.attachedSheet == nil }

        // No dialog behind a failure, in a closed window, or under search and Usage.
        func asksNothing(_ what: String) {
            run("document.title = 'asking'; document.title = String(confirm('Sure?'))")
            wait(what) {
                precondition(window.attachedSheet == nil, what)
                return page.view.title == "false"
            }
            run("document.title = ''")
            wait(what) { page.view.title == "" }
        }
        page.enter("localhost:\(port)/two")
        wait("two") { tab.name == "Two" && !page.loading }
        page.enter("no address")
        asksNothing("failed page")
        page.goBack()
        window.orderOut(nil)
        precondition(page.view.window != nil)
        asksNothing("closed window")
        precondition(!window.isVisible)
        window.orderFrontRegardless()
        let overlay = OverlayPanel("Usage", over: window, onClose: {}, view: EmptyView())
        asksNothing("overlay")
        overlay.dismiss()
        dialog("confirm('Sure?')", "OK", gives: "true")

        // A page behind another tab asks nothing.
        session.select(other)
        wait("hidden") { page.view.window == nil }
        run("document.title = String(confirm('Sure?'))")
        wait("no answer") { tab.name == "false" }
        precondition(window.attachedSheet == nil)
        session.select(tab)
        wait("front") { page.view.window != nil }

        // The server ends: the reason shows, and the address stays, also with a new one.
        window.makeFirstResponder(page.view)
        server.stop()
        page.reload()
        let silent = "localhost:\(port) did not answer. Check that the server is running."
        wait("failure") { page.failure == silent }
        precondition(
            !page.shown && page.text == "localhost:\(port)/two"
                && page.address?.absoluteString == "\(base)/two"
                && tab.name == "localhost:\(port)/two")
        precondition(tab.saved.address == "\(base)/two")
        wait("keyboard") { !page.view.hasKeyboard && panel.keyboardTab(of: session) === tab }
        page.enter("localhost:\(port)/new")
        precondition(page.failure == nil && page.loading)
        wait("failure") { page.failure == silent }
        precondition(page.text == "localhost:\(port)/new")

        // Try Again, once the server is back.
        server = TestServer(port: port)
        server.pages["/new"] = "<title>New</title>"
        wait("server") { server.port != 0 }
        page.reload()
        wait("new") { tab.name == "New" && page.shown && page.failure == nil }
        wait("keyboard back") { page.view.hasKeyboard }

        run("history.pushState(null, '', '/state')")
        wait("state") { page.text == "localhost:\(port)/state" && page.canGoBack }
        server.stop()
        page.reload()
        wait("failure") { page.failure == silent }
        page.goBack()
        wait("state back") {
            page.shown && page.failure == nil && page.text == "localhost:\(port)/new"
        }

        page.enter("http://no-such-host.invalid")
        wait("no host") { page.failure != nil }
        // Without a network, macOS gives another reason.
        precondition(
            [-1003, -1009].map {
                BrowserPage.reason(
                    NSError(domain: NSURLErrorDomain, code: $0), host: "no-such-host.invalid")
            }.contains(page.failure!), page.failure!)
        precondition(page.text == "http://no-such-host.invalid/")

        // A closed tab leaves no page behind that could still play or load something.
        weak var left: WKWebView?
        autoreleasepool {
            let closing = SideTab(.browser, in: project, address: "\(base)/new")
            session.add(closing)
            wait("closing") { closing.page!.opened && closing.page!.view.window != nil }
            left = closing.page!.view
            session.close(closing)
        }
        wait("released") { left == nil }
    }
}
