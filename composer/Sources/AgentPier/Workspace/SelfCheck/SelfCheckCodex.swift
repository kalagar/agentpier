import AppKit
import SwiftUI
import os

extension SessionHistory {
    /// `CodexChat` with stubs that speak the interface of codex-cli 0.180.0.
    @MainActor
    static func checkCodex(
        in folder: URL, stub: (String) -> Void, wait: (() -> Bool) -> Void,
        running: @escaping () -> Bool
    ) {
        let log = folder.appendingPathComponent("log")
        /// What Codex received since the last stub.
        func received() -> [[String: Any]] {
            ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n")
                .compactMap {
                    try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any]
                }
        }
        func parameters(_ method: String) -> [[String: Any]] {
            received().filter { $0["method"] as? String == method }.map {
                // The new-chat tool is on every new conversation; `checkOpenChat` covers it.
                ($0["params"] as! [String: Any]).filter { $0.key != "dynamicTools" }
            }
        }
        /// `ask` waits for a request, or ends with the input. `message` is the
        /// client's id of the last message.
        func codex(_ script: String) {
            try? FileManager.default.removeItem(at: log)
            stub(
                #"""
                log='\#(log.path)'
                ask() {
                  while IFS= read -r line; do
                    printf '%s\n' "$line" >> "$log"
                    case $line in *'"method":"'$1'"'*)
                      id=$(printf '%s' "$line" | sed 's/.*"id":\([0-9]*\).*/\1/')
                      case $line in *clientUserMessageId*) message=$(printf '%s' "$line" | sed 's/.*"clientUserMessageId":"\([^"]*\)".*/\1/');; esac
                      return;;
                    esac
                  done
                  exit 0
                }
                opened() { reply "{\"thread\":{\"id\":\"c1\"},\"approvalPolicy\":\"${2:-on-request}\",\"approvalsReviewer\":\"${1:-user}\",\"sandbox\":{\"type\":\"${3:-workspaceWrite}\"}}"; }
                request() { printf '{"id":%s,"method":"%s","params":{"threadId":"%s","turnId":"%s",%s}}\n' "$1" "$2" "${4:-c1}" "${5:-t1}" "$3"; }
                command() { request "$1" item/commandExecution/requestApproval "\"kind\":\"command\",\"itemId\":\"i\",\"command\":\"$2\",\"cwd\":\"/x\"" $3 $4; }
                question() { for step in started completed; do item $step "{\"type\":\"agentMessage\",\"id\":\"$1\",\"text\":\"Tea or coffee?\\n- Tea\\n- Coffee\",\"questions\":[{\"title\":\"Tea or coffee?\",\"options\":[\"Tea\",\"Coffee\"]}]}"; done; }
                answered() { while IFS= read -r line; do printf '%s\n' "$line" >> "$log"; case $line in *'"id":'$1[,}]*) return;; esac; done; exit 0; }
                reply() { printf '{"id":%s,"result":%s}\n' "$id" "$1"; }
                refuse() { printf '{"id":%s,"error":{"code":-32600,"message":"%s"}}\n' "$id" "$1"; }
                tell() { printf '{"method":"%s","params":{"threadId":"%s",%s}}\n' "$1" "${3:-c1}" "$2"; }
                text() { tell item/agentMessage/delta "\"itemId\":\"$1\",\"delta\":\"$2\""; }
                item() { tell "item/$1" "\"item\":$2"; }
                took() { item completed "{\"type\":\"userMessage\",\"id\":\"u\",\"clientId\":\"$message\",\"content\":[]}"; }
                begin() { tell turn/started "\"turn\":{\"id\":\"$1\",\"status\":\"inProgress\"}"; }
                finish() { tell turn/completed "\"turn\":{\"id\":\"$1\",\"status\":\"${2:-completed}\",\"error\":${3:-null}}"; }
                open() { ask initialize; reply '{}'; ask "thread??${1:-resume}"; opened; }
                turn() { ask 'turn??start'; reply "{\"turn\":{\"id\":\"$1\"}}"; begin "$1"; took; }
                \#(script)
                """#)
        }
        var returned: [String] = []
        var accepted: Bool?
        var failure: ResumeFailure?
        func start(
            _ prompt: Draft = "one", resuming id: String? = "c1",
            _ permission: PermissionMode = .askForApproval
        ) -> CodexChat {
            (returned, accepted, failure) = ([], nil, nil)
            let chat = CodexChat(
                agent: AgentID(rawValue: "codex"), directory: folder.path, model: "m",
                effort: "high", permission: permission,
                prompt: prompt, tab: UUID(), resuming: id)
            chat.onReturned = {
                returned += $0.map(\.text)
                accepted = $1
            }
            chat.onResumeFailed = { failure = $0 }
            return chat
        }
        func end(_ chat: CodexChat) {
            chat.stop()
            wait { !running() }
        }
        func texts(_ chat: CodexChat) -> [String] { chat.items.map(\.text) }

        // A new conversation: every kind of item, in order, and nothing twice.
        codex(
            #"""
            open start; turn t1
            tell warning '"message":"hidden"'; tell future/message '"x":1'; echo 'not json'
            item started '{"type":"agentMessage","id":"a","text":""}'; text a Fir; text a 'st te'
            tell item/agentMessage/delta '"itemId":"z","delta":"hidden"' c2
            tell turn/completed '"turn":{"id":"s1","status":"completed"}' c2
            item completed '{"type":"agentMessage","id":"a","text":"First text"}'
            item started '{"type":"commandExecution","id":"b","command":"ls","status":"inProgress"}'
            item completed '{"type":"commandExecution","id":"b","command":"ls","status":"failed","exitCode":1,"aggregatedOutput":"boom"}'
            item started '{"type":"fileChange","id":"c","changes":[],"status":"inProgress"}'
            item completed '{"type":"fileChange","id":"c","changes":[{"path":"a.swift","kind":{"type":"add"}}],"status":"completed"}'
            item completed '{"type":"fileChange","id":"d","changes":[{"path":"b.swift","kind":{"type":"update"}}],"status":"declined"}'
            item completed '{"type":"mcpToolCall","id":"e","server":"s","tool":"t","arguments":{},"status":"failed"}'
            item started '{"type":"webSearch","id":"f","query":""}'; item completed '{"type":"webSearch","id":"f","query":"plum"}'
            item completed '{"type":"futureItem","id":"g"}'; item completed '{"type":"reasoning","id":"h"}'
            text i Sec; item completed '{"type":"agentMessage","id":"i","text":"Second text"}'
            finish t1; ask never
            """#)
        var chat = start(resuming: nil)
        wait { !chat.busy }
        let shown = chat.items.map {
            $0.kind == .tool ? "\($0.toolName) \($0.output ?? "nil") \($0.failed)" : $0.text
        }
        precondition(
            shown == [
                "one", "First text", "Bash boom true", "Edit add a.swift false",
                "Edit update b.swift true",
                "s:t  true", "Search  false", "Second text",
            ])
        precondition(chat.items[6].input["query"] as? String == "plum")
        precondition(
            chat.answered && chat.sessionID == "c1" && chat.turn.finished == 1 && !chat.turn.stopped
        )
        precondition(chat.undelivered.isEmpty && accepted == nil && running())
        // The folder would change `config.toml`; see `startThread`.
        let opened = parameters("thread/start")[0]
        let limits = [
            "approvalPolicy": "on-request", "approvalsReviewer": "user",
            "sandbox": "workspace-write",
        ]
        precondition(opened as? [String: String] == limits)
        let sent = parameters("turn/start")[0]
        precondition(
            sent["model"] as? String == "m" && sent["effort"] as? String == "high"
                && sent["threadId"] as? String == "c1")
        end(chat)

        // Messages from before the conversation is open wait, in order. The
        // second joins the turn.
        codex(
            #"""
            open; turn t1; text a A; ask 'turn??start'; reply '{"turn":{"id":"t1"}}'; took; text b B
            finish t1; ask never
            """#)
        chat = start()
        precondition(
            chat.send("two") && texts(chat) == ["one", "two"] && chat.undelivered == ["one", "two"])
        wait { !chat.busy }
        precondition(
            texts(chat) == ["one", "two", "A", "B"] && chat.turn.finished == 1
                && chat.undelivered.isEmpty)
        let resumed = parameters("thread/resume")[0]
        precondition(
            resumed["threadId"] as? String == "c1" && resumed["cwd"] as? String == folder.path
                && limits.allSatisfy { resumed[$0.key] as? String == $0.value })
        end(chat)

        // An image alone, then with text and a file. Kept until Codex answers.
        let image = Attachment(path: testImage(in: folder, "one.png"))
        let file = Attachment(path: testFile(in: folder, "a b.txt"))
        codex(
            """
            open; turn t1; text a A; finish t1; turn t2; ask 'turn??interrupt'
            """)
        chat = start(Draft(text: "", attachments: [image]))
        precondition(chat.undelivered.map(\.attachments) == [[image]])
        wait { !chat.busy }
        precondition(
            chat.undelivered.isEmpty && chat.items[0].attachments == ["one.png"]
                && chat.items[0].text.isEmpty)
        precondition(
            parameters("turn/start")[0]["input"] as! [NSDictionary] == [
                ["type": "localImage", "path": image.path]
            ])
        precondition(chat.send(Draft(text: " go ", attachments: [file, image])))
        wait { parameters("turn/start").count == 2 }
        precondition(
            parameters("turn/start")[1]["input"] as! [NSDictionary]
                == [
                    ["type": "text", "text": "go\n\nAttached files:\n- \(file.path)"],
                    ["type": "localImage", "path": image.path],
                ])
        end(chat)
        // Refused at once, and by the turn. The image comes back with its text.
        for refusal in [
            "ask 'turn??start'; refuse 'bad image'",
            #"turn t1; finish t1 failed '{"message":"bad image"}'"#,
        ] {
            codex("open; \(refusal); ask never")
            chat = start(Draft(text: "look", attachments: [image]))
            var back: [Draft] = []
            chat.onReturned = { drafts, _ in back = drafts }
            wait { !chat.busy }
            precondition(
                back == [Draft(text: "look", attachments: [image])] && texts(chat) == ["bad image"]
                    && chat.undelivered.isEmpty)
            end(chat)
        }
        // Gone between Return and the start of Codex, which would not mind.
        let late = Attachment(path: testImage(in: folder, "late.png"))
        codex("open; ask never")
        chat = start(Draft(text: "look", attachments: [late]))
        try! FileManager.default.removeItem(atPath: late.path)
        wait { !chat.busy }
        precondition(
            returned == ["look"] && texts(chat) == ["“late.png” can't be found."]
                && parameters("turn/start").isEmpty)
        end(chat)

        // The turn ends just before the second message arrives. The third one's
        // reply comes after its turn.
        codex(
            #"""
            open; turn t1; text a A; ask 'turn??start'; finish t1; reply '{"turn":{"id":"t2"}}'; begin t2; took; text b B; finish t2
            ask 'turn??start'; begin t3; took; text c C; finish t3; reply '{"turn":{"id":"t3"}}'; ask never
            """#)
        chat = start()
        wait { chat.items.count == 2 }
        precondition(chat.busy && chat.send("two"))
        wait { !chat.busy }
        precondition(
            texts(chat) == ["one", "A", "two", "B"] && chat.turn.finished == 1 && accepted == nil)
        precondition(chat.send("three"))
        wait { !chat.busy }
        precondition(
            texts(chat).suffix(2) == ["three", "C"] && chat.turn.finished == 2 && accepted == nil)
        end(chat)

        // Refused, while the turn goes on.
        codex(
            "open; turn t1; text a A; ask 'turn??start'; refuse 'too much'; text a B; ask 'turn??start'; took; reply '{\"turn\":{\"id\":\"t1\"}}'; finish t1; ask never"
        )
        chat = start()
        wait { chat.items.count == 2 }
        precondition(chat.send("two"))
        wait { texts(chat) == ["one", "AB", "too much"] }
        precondition(
            chat.busy && returned == ["two"] && accepted == true && chat.items[2].kind == .notice)
        precondition(chat.send("three"))
        wait { !chat.busy }
        precondition(chat.turn.finished == 1 && returned == ["two"])
        end(chat)

        // Stop during a command. The old answer does not go on, and the next
        // message, sent at once, continues the conversation in a new process.
        codex(
            #"""
            open; turn t1; text a A; item started '{"type":"commandExecution","id":"b","command":"sleep","status":"inProgress"}'
            ask 'turn??interrupt'; reply '{}'; finish t1 interrupted; text a late; ask never
            """#)
        chat = start()
        wait { chat.items.count == 3 }
        chat.interrupt()
        precondition(chat.busy)
        wait { !chat.busy }
        precondition(
            chat.turn.stopped && chat.turn.finished == 0 && texts(chat) == ["one", "A", ""])
        precondition(
            chat.items[2].output == nil && chat.items[2].state == .stopped && accepted == nil
                && !chat.ended)
        precondition(parameters("turn/interrupt")[0]["turnId"] as? String == "t1")
        codex("open; turn t2; text c C; finish t2; ask never")
        precondition(chat.send("two") && chat.busy && !chat.turn.stopped)
        wait { !chat.busy }
        precondition(texts(chat) == ["one", "A", "", "two", "C"] && chat.turn.finished == 1)
        precondition(parameters("thread/resume")[0]["threadId"] as? String == "c1")
        end(chat)

        // Stop at the moment the answer ends, then a message.
        codex(
            "open; turn t1; text a A; ask 'turn??interrupt'; finish t1; refuse 'no active turn to interrupt'; ask never"
        )
        chat = start()
        wait { chat.items.count == 2 }
        chat.interrupt()
        wait { !chat.busy }
        precondition(texts(chat) == ["one", "A"] && chat.turn.stopped)
        codex("open; turn t2; finish t2; ask never")
        precondition(chat.send("two"))
        wait { !chat.busy }
        precondition(texts(chat) == ["one", "A", "two"] && accepted == nil)
        end(chat)

        // Codex does not react to Stop, and had not got to the second message.
        // A third one, sent after Stop, goes to the next process.
        codex(
            "open; turn t1; text a A; ask 'turn??start'; reply '{\"turn\":{\"id\":\"t1\"}}'; ask never"
        )
        chat = start()
        wait { chat.items.count == 2 }
        precondition(chat.send("two"))
        wait { parameters("turn/start").count == 2 }
        let pressed = Date()
        chat.interrupt()
        precondition(chat.send("three") && chat.busy)
        codex("open; turn t2; text c C; finish t2; ask never")
        wait { returned == ["two"] }
        precondition(Date().timeIntervalSince(pressed) < 2 && accepted == true)
        wait { !chat.busy }
        precondition(texts(chat) == ["one", "A", "three", "C"] && returned == ["two"])
        end(chat)

        // Stop before Codex took the message: it comes back. The conversation
        // was never saved, so the next message starts a new one.
        codex("open start; ask 'turn??start'; reply '{\"turn\":{\"id\":\"t1\"}}'; ask never")
        chat = start(resuming: nil)
        wait { !parameters("turn/start").isEmpty }
        chat.interrupt()
        wait { !chat.busy }
        precondition(returned == ["one"] && chat.items.isEmpty && chat.turn.stopped)
        codex(
            #"""
            ask initialize; reply '{}'; ask 'thread??resume'; refuse 'no rollout found for thread id c1'
            ask 'thread??start'; opened; turn t2; text a A; finish t2; ask never
            """#)
        precondition(chat.send("two"))
        wait { !chat.busy }
        precondition(texts(chat) == ["two", "A"] && failure == nil && !chat.ended)
        end(chat)

        // Stop before Codex announces the turn, and Codex does not react.
        let announce = folder.appendingPathComponent("announce").path
        codex(
            "open; ask 'turn??start'; while [ ! -e '\(announce)' ]; do sleep 0.02; done; reply '{\"turn\":{\"id\":\"t1\"}}'; begin t1; took; ask never"
        )
        chat = start()
        wait { !parameters("turn/start").isEmpty }
        chat.interrupt()
        FileManager.default.createFile(atPath: announce, contents: nil)
        wait { !chat.busy }
        precondition(
            chat.undelivered.isEmpty && accepted == nil && chat.turn.stopped
                && chat.turn.finished == 0)
        end(chat)

        // The same from a conversation that was saved: it is gone.
        codex(
            "ask initialize; reply '{}'; ask 'thread??resume'; refuse 'no rollout found for thread id c1'; ask never"
        )
        chat = start()
        precondition(chat.send("two"))
        wait { !chat.busy && !running() }
        precondition(
            failure?.reason == "no rollout found for thread id c1"
                && failure?.unsent == "one\n\ntwo")
        precondition(
            failure?.acceptedBefore == false && chat.ended && chat.items.isEmpty && accepted == nil)

        // Other errors do not end the tab, also when something else is missing.
        let other = "Model provider `x` not found"
        let refusing =
            "ask initialize; reply '{}'; ask 'thread??resume'; refuse '\(other)'; ask never"
        codex(refusing)
        chat = start()
        wait { !chat.busy && !running() }
        precondition(
            failure == nil && !chat.ended && returned == ["one"] && accepted == false
                && texts(chat) == [other])

        // Nor do they start a new conversation in place of one that was not saved yet.
        codex(
            "open start; turn t1; ask 'turn??interrupt'; reply '{}'; finish t1 interrupted; ask never"
        )
        chat = start(resuming: nil)
        wait { chat.undelivered.isEmpty }
        chat.interrupt()
        wait { !chat.busy && !running() }
        codex(refusing)
        precondition(chat.send("two"))
        wait { !chat.busy && !running() }
        precondition(parameters("thread/start").isEmpty && failure == nil && !chat.ended)
        precondition(returned == ["two"] && texts(chat) == ["one", other])

        // The turn ends early, and only then comes the reply that the second
        // message had joined it.
        for stop in [false, true] {
            codex(
                """
                open; turn t1; text a A; ask 'turn??start'; second=$id; \(stop ? "ask 'turn??interrupt'; finish t1 interrupted" : "finish t1 failed '{\"message\":\"offline\"}'")
                id=$second; reply '{"turn":{"id":"t1"}}'; ask never
                """)
            chat = start()
            wait { chat.items.count == 2 }
            precondition(chat.send("two"))
            if stop {
                wait { parameters("turn/start").count == 2 }
                chat.interrupt()
            }
            wait { !chat.busy }
            precondition(returned == ["two"] && chat.undelivered.isEmpty && !chat.ended)
            precondition(texts(chat) == (stop ? ["one", "A"] : ["one", "A", "offline"]))
            end(chat)
        }

        // Codex ends during a turn, with a reason and without. It starts again
        // for the next message.
        for reason in ["", "made-up reason"] {
            codex(
                "echo 'old noise' >&2; open; turn t1; sleep 0.1; text a A; ask 'turn??start'; printf '\\033[2m2026-01-02T03:04:05Z\\033[0m ERROR a log line\\n' >&2; \(reason.isEmpty ? "" : "echo '\(reason)' >&2;") exit 1"
            )
            chat = start()
            wait { chat.items.count == 2 }
            precondition(chat.send("two"))
            wait { !chat.busy && !running() }
            precondition(
                texts(chat) == [
                    "one", "A", reason.isEmpty ? "Codex stopped before finishing." : reason,
                ])
            precondition(
                chat.turn.stopped && !chat.ended && returned == ["two"] && accepted == true)
            codex("open; turn t2; text c C; finish t2; ask never")
            precondition(chat.send("three"))
            wait { !chat.busy }
            precondition(texts(chat).suffix(2) == ["three", "C"])
            precondition(
                limits.allSatisfy { parameters("thread/resume")[0][$0.key] as? String == $0.value })
            end(chat)
        }

        // It cannot start, or does not answer.
        codex("exec 1>&-; sleep 0.2; echo 'command not found: codex' >&2; exit 127")
        chat = start()
        wait { !chat.busy && !running() }
        precondition(
            texts(chat) == ["command not found: codex"] && returned == ["one"] && accepted == false
                && !chat.ended)
        let timeout = CodexChat.replyTimeout
        CodexChat.replyTimeout = .milliseconds(300)
        codex("ask never")
        chat = start()
        wait { !chat.busy && !running() }
        CodexChat.replyTimeout = timeout
        precondition(
            texts(chat) == ["Codex did not answer."] && returned == ["one"] && !chat.ended
                && failure == nil)

        // No answer to a second message: the running turn goes on past the
        // limit, and the message comes back after it.
        codex("open; turn t1; text a A; ask 'turn??start'; sleep 1; text a B; finish t1; ask never")
        chat = start()
        wait { chat.items.count == 2 }
        CodexChat.replyTimeout = .milliseconds(300)
        precondition(chat.send("two"))
        wait { !chat.busy && !running() }
        CodexChat.replyTimeout = timeout
        precondition(
            texts(chat) == ["one", "AB", "Codex did not answer."] && returned == ["two"]
                && !chat.ended)
        let nowhere = CodexChat(
            agent: AgentID(rawValue: "codex"), directory: "/nonexistent/a", model: nil, effort: nil,
            prompt: "one", tab: UUID())
        nowhere.onReturned = {
            returned = $0.map(\.text)
            accepted = $1
        }
        returned = []
        wait { !nowhere.busy }
        precondition(
            returned == ["one"] && nowhere.items.count == 1
                && nowhere.items[0].text.hasPrefix("Could not start Codex"))

        // One notice for all retries of a turn; the next turn works.
        codex(
            #"""
            open; turn t1; for n in 1 2 3; do tell error "\"turnId\":\"t1\",\"willRetry\":true,\"error\":{\"message\":\"Reconnecting... $n/3\"}"; done
            tell error '"turnId":"t1","willRetry":false,"error":{"message":"offline"}'; finish t1 failed '{"message":"offline"}'
            turn t2; finish t2 failed '{"message":"signed out"}'; turn t3; finish t3; ask never
            """#)
        chat = start()
        for message in ["two", "three"] {
            wait { !chat.busy }
            precondition(chat.send(Draft(text: message)))
        }
        wait { !chat.busy }
        precondition(
            texts(chat) == ["one", "offline", "two", "signed out", "three"] && accepted == nil)
        end(chat)

        // Another reviewer, approval policy or sandbox: no turn, and the message comes back.
        for (step, wrong) in ["start", "resume"].flatMap({ step in
            ["auto_review", "user never", "user on-request dangerFullAccess"].map { (step, $0) }
        }) {
            codex("ask initialize; reply '{}'; ask 'thread??\(step)'; opened \(wrong); ask never")
            chat = start(resuming: step == "start" ? nil : "c1")
            wait { !chat.busy && !running() }
            precondition(
                parameters("turn/start").isEmpty && returned == ["one"] && !chat.ended
                    && chat.items.count == 1)
            precondition(
                chat.items[0].kind == .notice
                    && chat.items[0].text.contains(wrong.split(separator: " ").last!))
            precondition(chat.permission == (wrong == "auto_review" ? .approveForMe : .custom))
        }

        // Each level at the start, as Codex confirms it.
        let levels: [(PermissionMode, String, [String])] = [
            (.readOnly, "user on-request readOnly", ["on-request", "user", "read-only"]),
            (.askForApproval, "user", ["on-request", "user", "workspace-write"]),
            (.approveForMe, "auto_review", ["on-request", "auto_review", "workspace-write"]),
            (.fullAccess, "user never dangerFullAccess", ["never", "user", "danger-full-access"]),
        ]
        func asked(_ values: [String: Any]) -> [String?] {
            ["approvalPolicy", "approvalsReviewer", "sandbox"].map { values[$0] as? String }
        }
        for (level, reply, values) in levels {
            codex(
                "ask initialize; reply '{}'; ask 'thread??start'; opened \(reply); turn t1; finish t1; ask never"
            )
            chat = start(resuming: nil, level)
            wait { !chat.busy }
            precondition(
                asked(parameters("thread/start")[0]) == values && chat.permission == level
                    && texts(chat) == ["one"])
            precondition(parameters("turn/start")[0]["sandboxPolicy"] == nil)
            end(chat)
        }

        // The account's own setting: nothing is asked for, and the report shows.
        codex(
            "ask initialize; reply '{}'; ask 'thread??start'; opened user never; turn t1; finish t1; ask never"
        )
        chat = start(resuming: nil, .account)
        wait { !chat.busy }
        precondition(parameters("thread/start")[0].isEmpty && chat.permission == .custom)
        end(chat)

        // Continued with it: named, because Codex would keep the conversation's last level.
        codex(
            "ask initialize; reply '{}'; ask 'thread??start'; opened user never; ask 'thread??resume'; opened user never; turn t1; finish t1; ask never"
        )
        chat = start("one", resuming: "c1", .account)
        wait { !chat.busy }
        precondition(parameters("thread/start")[0] as? [String: Bool] == ["ephemeral": true])
        precondition(asked(parameters("thread/resume")[0]) == ["never", "user", "workspace-write"])
        precondition(chat.permission == .custom && chat.sessionID == "c1" && texts(chat) == ["one"])
        end(chat)

        // Picked while a turn runs: the message waits for the turn's end, and another chat keeps its level.
        codex(
            #"""
            open; turn t1; text a A; ask never
            """#)
        let second = start()
        wait { texts(second) == ["one", "A"] }
        let turnEnd = folder.appendingPathComponent("turn-end").path
        codex(
            #"""
            open; turn t1; text a A; while [ ! -e '\#(turnEnd)' ]; do IFS= read -t 1 -r line && printf '%s\n' "$line" >> "$log"; done; finish t1
            ask 'turn??start'; refuse no; turn t2; finish t2
            ask 'turn??start'; tell thread/settings/updated '"threadSettings":{"approvalPolicy":"on-request","approvalsReviewer":"user","sandboxPolicy":{"type":"workspaceWrite"}}'
            reply '{"turn":{"id":"t3"}}'; begin t3; took; finish t3; ask never
            """#)
        chat = start()
        wait { texts(chat) == ["one", "A"] }
        chat.setPermission(.readOnly)
        precondition(
            chat.send("two") && chat.permission == .readOnly && second.permission == .askForApproval
        )
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        precondition(parameters("turn/start").count == 1 && chat.undelivered == ["two"])
        FileManager.default.createFile(atPath: turnEnd, contents: nil)
        func sandbox(_ index: Int) -> String? {
            (parameters("turn/start")[index]["sandboxPolicy"] as? [String: Any])?["type"] as? String
        }
        // Refused, so the next message asks for the level again.
        wait { returned == ["two"] && !chat.busy }
        precondition(sandbox(1) == "readOnly" && chat.permission == .readOnly)
        precondition(chat.send("three"))
        wait { !chat.busy }
        precondition(sandbox(2) == "readOnly" && chat.permission == .readOnly)
        // Codex reports another level than the one asked for.
        chat.setPermission(.fullAccess)
        precondition(chat.send("four"))
        wait { !chat.busy }
        precondition(sandbox(3) == "dangerFullAccess" && chat.permission == .askForApproval)
        second.stop()
        end(chat)

        /// AgentPier's reply to a request from Codex, whose number is unchanged.
        func answer(_ number: NSObject) -> [String: Any]? {
            received().last { $0["method"] == nil && $0["id"] as? NSObject == number }
        }
        func result(_ number: NSObject) -> NSDictionary? {
            answer(number)?["result"] as? NSDictionary
        }
        func boxes(_ card: ApprovalRequest?) -> [String] {
            card?.blocks.map { $0.label.isEmpty ? $0.text : "\($0.label): \($0.text)" } ?? []
        }

        // Every kind of request, all open at once, with each button.
        let allowed: [NSDictionary] = [
            ["decision": "accept"], ["decision": "accept"], ["decision": "accept"],
            ["decision": "accept"],
            [
                "permissions": [
                    "network": ["enabled": true],
                    "fileSystem": [
                        "read": NSNull(), "write": ["/plum"], "globScanMaxDepth": 3,
                        "entries": [
                            ["path": ["type": "path", "path": "/plum"], "access": "write"],
                            [
                                "path": ["type": "glob_pattern", "pattern": "/fig/*"],
                                "access": "read",
                            ],
                            [
                                "path": ["type": "special", "value": ["kind": "root"]],
                                "access": "read",
                            ],
                        ],
                    ],
                ], "scope": "turn",
            ],
            ["action": "accept", "content": [:] as [String: Any], "_meta": NSNull()],
            ["action": "accept", "content": [:] as [String: Any], "_meta": NSNull()],
        ]
        let form = "mcpServer/elicitation/request"
        for button in ["Allow", "Always Allow", "Deny"] {
            codex(
                #"""
                open; turn t1; word=$(printf '%05995d' 0)
                request 0 item/commandExecution/requestApproval '"kind":"command","itemId":"i","command":"'$word' plum","cwd":"/x","reason":"Needs it","availableDecisions":["accept",{"acceptWithExecpolicyAmendment":{"execpolicy_amendment":["a"]}},"cancel"]'
                request '"w"' item/commandExecution/requestApproval '"kind":"writeStdin","itemId":"i","approvalId":"a","command":"write_stdin 1 plum","cwd":"/x","availableDecisions":["accept","cancel"]'
                request 2 item/commandExecution/requestApproval '"itemId":"i","command":"ls","cwd":"/x","networkApprovalContext":{"host":"plum.example","protocol":"https"},"additionalPermissions":{"network":null,"fileSystem":{"read":["/fig"],"write":null}},"availableDecisions":["accept","decline","cancel"]'
                item started '{"type":"fileChange","id":"f","status":"inProgress","changes":[{"path":"/x/a","kind":{"type":"add"},"diff":"old"}]}'
                request 3 item/fileChange/requestApproval '"itemId":"f","reason":null,"grantRoot":"/x"'
                tell item/fileChange/patchUpdated '"turnId":"t1","itemId":"f","changes":[{"path":"/x/a","kind":{"type":"add"},"diff":"new"},{"path":"/x/b","kind":{"type":"delete"},"diff":"gone"},{"path":"/x/c","kind":{"type":"update","move_path":"/x/d"},"diff":"moved"},{"path":"/x/e","kind":{"type":"update","move_path":null},"diff":"+1"}]'
                request 4 item/permissions/requestApproval '"itemId":"i","cwd":"/x","reason":"For now","permissions":{"network":{"enabled":true},"fileSystem":{"read":null,"write":["/plum"],"globScanMaxDepth":3,"entries":[{"path":{"type":"path","path":"/plum"},"access":"write"},{"path":{"type":"glob_pattern","pattern":"/fig/*"},"access":"read"},{"path":{"type":"special","value":{"kind":"root"}},"access":"read"}]}}'
                request 5 mcpServer/elicitation/request '"serverName":"plum","mode":"form","_meta":{"codex_approval_kind":"mcp_tool_call","persist":["session","always"],"tool_name":"water_plants","tool_params":{"liters":2}},"message":"Run it?","requestedSchema":{"type":"object","properties":{}}'
                request 6 mcpServer/elicitation/request '"serverName":"plum","mode":"form","_meta":null,"message":"Water now?","requestedSchema":{"type":"object","properties":{}}'
                text a A; answered 6; finish t1; ask never
                """#)
            chat = start()
            wait { texts(chat).contains("A") }
            let cards = chat.approvals
            precondition(
                cards.map(\.title) == [
                    "Allow Codex to run this command?",
                    "Allow Codex to type this into a running command?",
                    "Allow Codex to run this command?",
                    "Allow Codex to change these files?",
                    "Allow Codex to have more access for this turn?",
                    "Allow Codex to use plum: water_plants?", "Allow Codex to use plum?",
                ])
            precondition(
                cards.map(\.reason) == ["Needs it", "", "", "", "For now", "Run it?", "Water now?"])
            precondition(cards.map(\.folder) == ["/x", "/x", "/x", "", "/x", "", ""])
            precondition(
                cards.map(\.suggestions.isEmpty) == [false, true, true, true, true, true, true])
            precondition(
                boxes(cards[0])[0].count == 6000
                    && boxes(cards[0])[0].showingHidden.inParts.joined().hasSuffix(" plum"))
            precondition(boxes(cards[1]) == ["write_stdin 1 plum"])
            precondition(boxes(cards[2]) == ["ls", "Network: plum.example (https)", "Read: /fig"])
            precondition(
                boxes(cards[3]) == [
                    "Add /x/a: new", "Delete /x/b: gone", "Move /x/c to /x/d: moved",
                    "Change /x/e: +1",
                    "Write to this whole folder, possibly until this Codex session ends: /x",
                ])
            precondition(
                boxes(cards[4]) == [
                    "Network: Any address", "Read: /fig/* (pattern)\n/ (the whole Mac)",
                    "Read and write: /plum",
                    "Patterns: Up to 3 folders deep",
                ])
            precondition(
                boxes(cards[5]) == ["Inputs: {\n  \"liters\" : 2\n}"] && boxes(cards[6]).isEmpty)
            precondition(received().allSatisfy { $0["method"] != nil })  // Nothing is allowed by itself.
            // The second one first: each answer goes to its own request.
            for index in [1, 0, 2, 3, 4, 5, 6] {
                if button == "Deny" {
                    chat.deny(cards[index])
                } else {
                    chat.allow(cards[index], always: button != "Allow", answers: nil)
                }
                precondition(!chat.approvals.contains { $0.id == cards[index].id })
            }
            chat.allow(cards[0], always: false, answers: nil)  // Too late.
            wait { !chat.busy }
            let numbers: [NSObject] =
                [0 as NSNumber, "w" as NSString] + (2...6).map { $0 as NSNumber }
            var expected = allowed
            if button == "Always Allow" { expected[0] = ["decision": "acceptForSession"] }
            if button == "Deny" {
                expected =
                    Array(repeating: ["decision": "decline"], count: 4) + [
                        ["permissions": [:] as [String: Any], "scope": "turn"]
                    ]
                    + Array(
                        repeating: ["action": "decline", "content": NSNull(), "_meta": NSNull()],
                        count: 2)
            }
            precondition(zip(numbers, expected).allSatisfy { result($0) == $1 })
            precondition(received().filter { $0["method"] == nil }.count == numbers.count)
            end(chat)
        }

        // What cannot be shown is refused, and the turn goes on.
        let approve = "item/commandExecution/requestApproval"
        let access = "item/permissions/requestApproval"
        let no = #"{"decision":"decline"}"#
        let nothing = #"{"permissions":{},"scope":"turn"}"#
        let declined = #"{"action":"decline","content":null,"_meta":null}"#
        let refused: [(method: String, params: String, reply: String?, notice: String)] = [
            (approve, #""itemId":"i","cwd":"/x""#, no, "a command"),
            (approve, #""itemId":"i","cwd":"/x","kind":"future","command":"ls""#, no, "a command"),
            (
                approve,
                #""itemId":"i","cwd":"/x","command":"ls","additionalPermissions":{"future":true}"#,
                no, "a command"
            ),
            (
                approve, #""itemId":"i","cwd":"/x","command":"ls","networkApprovalContext":{}"#, no,
                "a command"
            ),
            ("item/fileChange/requestApproval", #""itemId":"missing""#, no, "a file change"),
            (
                access,
                #""cwd":"/x","permissions":{"network":null,"fileSystem":{"entries":[{"path":{"type":"special","value":{"kind":"unknown","path":"p"}},"access":"read"}]}}"#,
                nothing, "more access"
            ),
            (
                access, #""cwd":"/x","permissions":{"network":{"enabled":true},"camera":true}"#,
                nothing, "more access"
            ),
            (access, #""cwd":"/x","permissions":{}"#, nothing, "more access"),
            (
                form,
                #""serverName":"plum","mode":"form","_meta":null,"message":"?","requestedSchema":{"type":"object","properties":{"liters":{"type":"number"}}}"#,
                declined, "a form from plum"
            ),
            (
                form,
                #""serverName":"plum","mode":"openaiForm","_meta":null,"message":"?","requestedSchema":{}"#,
                declined, "a form from plum"
            ),
            (
                form,
                #""serverName":"plum","mode":"url","_meta":null,"message":"?","url":"https://plum.example","elicitationId":"e""#,
                declined, "a website for plum: https://plum.example"
            ),
            (
                form,
                #""serverName":"plum","mode":"form","_meta":{"codex_approval_kind":"future"},"message":"?","requestedSchema":{"type":"object","properties":{}}"#,
                declined, "a request from plum"
            ),
            (
                "item/tool/requestUserInput",
                #""itemId":"i","questions":[{"id":"q","header":"","question":"Password?","isOther":true,"isSecret":true,"options":null}]"#,
                nil, "a secret"
            ),
            ("account/chatgptAuthTokens/refresh", #""reason":"unauthorized""#, nil, "the sign-in"),
            ("future/request", #""x":1"#, nil, "future/request"),
        ]
        codex(
            "open; turn t1\n"
                + refused.enumerated().map {
                    "request \(100 + $0.offset) \($0.element.method) '\($0.element.params)'"
                }.joined(separator: "\n")
                + "\nanswered \(99 + refused.count); text a A; finish t1; ask never")
        chat = start()
        wait { !chat.busy }
        precondition(
            chat.approvals.isEmpty && texts(chat).first == "one" && texts(chat).last == "A"
                && chat.items.count == refused.count + 2)
        for (index, expected) in refused.enumerated() {
            let item = chat.items[index + 1]
            let number = (100 + index) as NSNumber
            precondition(item.kind == .notice && item.text.contains(expected.notice), item.text)
            let reply = expected.reply.map {
                try! JSONSerialization.jsonObject(with: Data($0.utf8)) as! NSDictionary
            }
            precondition(
                result(number) == reply && (answer(number)?["error"] == nil) == (reply != nil))
        }
        end(chat)

        // A change that can no longer be shown takes its card away.
        codex(
            #"""
            open; turn t1; item started '{"type":"fileChange","id":"f","changes":[{"path":"/x/a","kind":{"type":"add"},"diff":""}]}'
            request 3 item/fileChange/requestApproval '"itemId":"f"'
            tell item/fileChange/patchUpdated '"itemId":"f","changes":[{"path":"/x/a","kind":{"type":"future"},"diff":""}]'
            answered 3; finish t1; ask never
            """#)
        chat = start()
        wait { !chat.busy }
        precondition(chat.approvals.isEmpty && result(3 as NSNumber) == ["decision": "decline"])
        end(chat)

        // Withdrawn: by Codex, with its turn (also a subagent's), and with the
        // process. A question inside an answer stays when only the turn ends.
        let gate = folder.appendingPathComponent("gate").path
        func go() { FileManager.default.createFile(atPath: gate, contents: nil) }
        let hold = "while [ ! -e '\(gate)' ]; do sleep 0.02; done; rm '\(gate)'"
        codex(
            """
            open; turn t1; command 1 one; command '"1"' two; command 2 three; command 3 four c2 s1; question q; \(hold)
            tell serverRequest/resolved '"requestId":"1"'; \(hold); finish t1; \(hold)
            tell turn/completed '"turn":{"id":"s1","status":"completed"}' c2; \(hold); exit 0
            """)
        chat = start()
        func open() -> [String] { chat.approvals.map { $0.isQuestion ? "?" : $0.blocks[0].text } }
        wait { open() == ["one", "two", "three", "four", "?"] }
        go()
        wait { open() == ["one", "three", "four", "?"] }
        go()
        wait { open() == ["four", "?"] }
        precondition(!chat.busy)
        go()
        wait { open() == ["?"] }
        precondition(texts(chat) == ["one"])
        go()
        wait { !running() && chat.approvals.isEmpty }
        let asked = "Tea or coffee?\n- Tea\n- Coffee"
        precondition(
            texts(chat) == ["one", asked, "Codex stopped while it waited for your answer."]
                && chat.turn.stopped)
        precondition(received().allSatisfy { $0["method"] != nil })
        end(chat)

        // Stop, and the end of the process during the turn.
        codex(
            "open; turn t1; command 1 one; question q; ask 'turn??interrupt'; command 2 two; answered 2; finish t1 interrupted; ask never"
        )
        chat = start()
        wait { chat.approvals.count == 2 }
        chat.interrupt()
        precondition(chat.approvals.isEmpty)
        wait { !chat.busy && !running() }
        precondition(
            chat.approvals.isEmpty && texts(chat) == ["one", asked] && answer(1 as NSNumber) == nil)
        precondition(result(2 as NSNumber) == ["decision": "decline"])
        codex("open; turn t1; command 1 one; \(hold); exit 1")
        chat = start()
        wait { chat.approvals.count == 1 }
        go()
        wait { !chat.busy && !running() }
        precondition(chat.approvals.isEmpty && chat.turn.stopped)

        // Questions inside answers, shown once: answered during the turn,
        // skipped after it, and closed by a normal message.
        codex(
            """
            open; turn t1; question q; ask 'turn??start'; reply '{"turn":{"id":"t1"}}'; took; question r; finish t1
            turn t2; question s; ask 'turn??start'; reply '{"turn":{"id":"t2"}}'; took; finish t2; ask never
            """)
        chat = start()
        wait { chat.approvals.count == 1 }
        precondition(texts(chat) == ["one"] && chat.approvals[0].isQuestion)
        let card = chat.approvals[0].input["questions"] as! [[String: Any]]
        precondition(card.count == 1 && card[0]["question"] as? String == "Tea or coffee?")
        precondition(
            (card[0]["options"] as! [[String: String]]).map { $0["label"] } == ["Tea", "Coffee"])
        chat.allow(chat.approvals[0], always: false, answers: ["0": "Coffee"])
        wait { !chat.busy }
        precondition(texts(chat) == ["one", asked, "Coffee"] && chat.approvals.count == 1)
        chat.deny(chat.approvals[0])
        wait { chat.approvals.count == 1 }
        precondition(chat.busy && chat.send("water"))
        precondition(chat.approvals.isEmpty)
        wait { !chat.busy }
        precondition(texts(chat) == ["one", asked, "Coffee", asked, "No answer", asked, "water"])
        precondition(chat.items.filter(\.isAnswer).map(\.text) == ["Coffee", "No answer"])
        let messages = parameters("turn/start").map {
            ($0["input"] as! [[String: Any]])[0]["text"] as! String
        }
        precondition(messages == ["one", "Coffee", "No answer", "water"] && accepted == nil)
        end(chat)

        // An answer that did not arrive comes back to the message box. "No answer" does not.
        for ending in [
            "ask never",
            "reply '{\"turn\":{\"id\":\"t1\"}}'; finish t1 failed '{\"message\":\"offline\"}'; ask never",
            "exit 1",
        ] {
            for skip in [false, true] {
                codex("open; turn t1; question q; ask 'turn??start'; \(ending)")
                chat = start()
                wait { chat.approvals.count == 1 }
                if skip {
                    chat.deny(chat.approvals[0])
                } else {
                    chat.allow(chat.approvals[0], always: false, answers: ["0": "Coffee"])
                }
                precondition(chat.undelivered == (skip ? [] : ["Coffee"]))
                precondition(texts(chat) == ["one", asked, skip ? "No answer" : "Coffee"])
                wait { parameters("turn/start").count == 2 }
                if ending == "ask never" { chat.interrupt() }
                wait { !chat.busy }
                precondition(returned == (skip ? [] : ["Coffee"]) && chat.undelivered.isEmpty)
                precondition(
                    texts(chat).contains("No answer") == skip && !texts(chat).contains("Coffee"))
                end(chat)
            }
        }

        // The same card for questions sent as a request, answered by their ids.
        let two =
            #""itemId":"i","questions":[{"id":"q1","header":"","question":"Tea?","isOther":true,"isSecret":false,"options":[{"label":"Yes","description":"Hot"}]},{"id":"q2","header":"","question":"Why?","isOther":true,"isSecret":false,"options":null}]"#
        let input = "item/tool/requestUserInput"
        codex(
            "open; turn t1; request 7 \(input) '\(two)'; request 8 \(input) '\(two)'; request 9 \(input) '\(two)'; answered 7; answered 8; ask 'turn??start'; reply '{\"turn\":{\"id\":\"t1\"}}'; took; finish t1; ask never"
        )
        chat = start()
        wait { chat.approvals.count == 3 }
        let pair = chat.approvals[0].input["questions"] as! [[String: Any]]
        precondition(
            pair.map { $0["question"] as? String } == ["Tea?", "Why?"]
                && (pair[1]["options"] as! [Any]).isEmpty)
        chat.allow(chat.approvals[0], always: false, answers: ["q1": "Yes", "q2": "plum"])
        chat.deny(chat.approvals[0])
        precondition(chat.send("go on") && chat.approvals.isEmpty)
        wait { !chat.busy }
        let both = "Tea?\n- Yes\n\nWhy?"
        precondition(
            texts(chat) == ["one", both, "Tea?: Yes\nWhy?: plum", both, "No answer", both, "go on"])
        precondition(
            chat.items.filter(\.isAnswer).map(\.text) == ["Tea?: Yes\nWhy?: plum", "No answer"])
        precondition(
            result(7 as NSNumber) == [
                "answers": ["q1": ["answers": ["Yes"]], "q2": ["answers": ["plum"]]]
            ])
        for number in [8, 9] {
            precondition(result(number as NSNumber) == ["answers": [:] as [String: Any]])
        }
        end(chat)

        // Each reason to hide Always Allow, one at a time. The first has none.
        let lasting =
            #""availableDecisions":["accept",{"acceptWithExecpolicyAmendment":{"execpolicy_amendment":["a"]}},"cancel"]"#
        let plain = #""itemId":"i","command":"ls","cwd":"/x""#
        codex(
            "open; turn t1\n"
                + [
                    "\(plain),\(lasting)", plain,
                    #"\#(plain),"availableDecisions":["accept","decline","cancel"]"#,
                    #"\#(plain),\#(lasting),"networkApprovalContext":{"host":"plum.example"}"#,
                    #"\#(plain),\#(lasting),"kind":"writeStdin""#,
                ]
                .enumerated().map { "request \($0.offset) \(approve) '\($0.element)'" }.joined(
                    separator: "\n") + "\nask never")
        chat = start()
        wait { chat.approvals.count == 5 }
        precondition(chat.approvals.map(\.suggestions.isEmpty) == [false, true, true, true, true])
        end(chat)

        // A withdrawn request gets no reply, also when its button is still
        // pressed. A message beside an open approval joins the turn.
        codex(
            #"open; turn t1; command 1 one; command 2 two; \#(hold); tell serverRequest/resolved '"requestId":1'; ask 'turn??start'; reply '{"turn":{"id":"t1"}}'; took; text a A; answered 2; finish t1; ask never"#
        )
        chat = start()
        wait { open() == ["one", "two"] }
        let withdrawn = chat.approvals[0]
        go()
        wait { open() == ["two"] }
        chat.allow(withdrawn, always: false, answers: nil)
        chat.deny(withdrawn)
        precondition(chat.send("two") && open() == ["two"])
        wait { texts(chat).contains("A") }
        precondition(
            open() == ["two"] && parameters("turn/start").count == 2 && answer(2 as NSNumber) == nil
        )
        chat.allow(chat.approvals[0], always: false, answers: nil)
        wait { !chat.busy }
        precondition(
            result(2 as NSNumber) == ["decision": "accept"] && answer(1 as NSNumber) == nil
                && returned.isEmpty)
        end(chat)

        checkTab(
            in: folder, codex: codex, wait: wait, go: go, hold: hold, running: running,
            parameters: parameters, received: received)

        // The cards of Claude, and text that must not hide anything.
        func claude(_ tool: String, _ input: [String: Any]) -> ApprovalRequest {
            ApprovalRequest(id: "c", toolName: tool, input: input, suggestions: [])
        }
        let bash = claude("Bash", ["command": "ls", "description": "List"])
        precondition(
            bash.title == "Allow Claude to run this command?" && bash.reason == "List"
                && boxes(bash) == ["ls"])
        precondition(
            claude("WebFetch", ["url": "u"]).title == "Allow Claude to use WebFetch?"
                && claude("Bash", ["command": "ls"]).reason.isEmpty)
        precondition("a\u{202E}b\u{1B}\tc\r\nd".showingHidden == "a\\u{202e}b\\u{1b}\tc\nd")
        let lines = (0..<250).map(String.init).joined(separator: "\n")
        precondition(
            lines.inParts.count == 3 && lines.inParts.joined(separator: "\n") == lines
                && "".inParts == [""])
    }

}
