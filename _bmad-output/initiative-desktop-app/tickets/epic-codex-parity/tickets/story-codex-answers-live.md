---
id: 1
type: story
title: "Codex answers live"
parent: epic-codex-parity
covers: ["E02-REQ-01", "E02-REQ-02", "E02-REQ-03", "E02-REQ-04", "E02-REQ-05", "E02-REQ-06", "E02-REQ-07", "E02-REQ-16"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-2", "INV-3", "INV-4", "INV-5", "INV-6", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-codex-parity/epic-codex-parity.md"]
after: ["1.3", "1.4"]
refined: true
hitl: false
risk: medium
---

# Codex answers live

## Description

Codex answers appear word by word, and Mansour can stop Codex or add a message while it works. Today a Codex answer shows only when it is complete, and a message cannot be sent before that.

- **How:** AgentPier talks to Codex through its app interface (`codex app-server`) instead of starting `codex exec` for every message.
- **Older conversations:** they continue in the same tab. Nothing has to be converted.
- **Stop:** ends the turn. The text received so far stays, and the next message continues the conversation.
- **Message while working:** it joins the running turn. If that turn has just ended, it starts the next one.
- **Lost connection:** the tab shows the reason. The next message starts Codex again and continues the conversation.
- **Permissions:** unchanged in this story. Codex works inside the project's limits and does not ask. Approvals follow in "Codex asks first", with the new permission note.
- **Look:** as today. Figma's tables, code blocks and diffs belong to the readable transcript epic.

## Requirements

- **E02-REQ-01 — Live text:** WHILE Codex writes an answer, AgentPier shall show the text as it arrives.
- **E02-REQ-02 — Same choices:** AgentPier shall run each Codex tab with the account, model, effort and folder shown in that tab.
- **E02-REQ-03 — Older conversations:** WHEN Mansour sends a message in a Codex conversation from before this change, AgentPier shall continue that conversation.
- **E02-REQ-04 — Stop:** WHEN Mansour presses Stop, AgentPier shall end the current Codex turn.
- **E02-REQ-05 — After Stop:** WHEN Mansour sends a message after Stop, AgentPier shall continue the same conversation.
- **E02-REQ-06 — Message while working:** WHEN Mansour sends a message while Codex works, AgentPier shall add it to the running turn.
- **E02-REQ-07 — Connection lost:** IF the Codex process ends during a turn, THEN AgentPier shall show the reason in its tab.
- **E02-REQ-16 (OKR-1) — Days used:** WHEN Mansour sends the first message of a day in a Codex tab, AgentPier shall log the date.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-4` (Close is safe), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: what Codex may do, and the permission note below the message box.
- Must not change: Claude tabs, and Codex sessions started from the cmux launcher.
- Must not change: what "Conversations continue" does for stopped tabs, leftover agents and failed resumes also holds for Codex after this change.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E02-REQ-01 | Ask Codex for a long answer | Text appears in many small steps while Codex still works, not in one block at the end | By hand in the app |
| E02-REQ-01 | A recorded turn with two text messages and a command between them | Two answers and one command card in the right order; no text missing or doubled when the final message arrives | Self-check |
| E02-REQ-01 | Codex edits a file, runs a command that fails, and searches the web | Each shows as a card, as before this change; the failed one is marked | Self-check; look by hand |
| E02-REQ-01 | A recorded turn with message types that AgentPier does not know | They are skipped, and the rest shows | Self-check |
| E02-REQ-02 | Two tabs in different projects with different accounts, models and effort levels, both working at once | Each conversation is saved under its own account, and its record names the folder, model and effort of its tab | By hand in the app |
| E02-REQ-02 | Restart, then send a message in both tabs | The same account, folder, model and effort are used again | By hand in the app |
| E02-REQ-03 | Before installing this change, tell Codex a word and quit. Open the new build, and ask for the word | Earlier messages show, and Codex answers with the word in the same conversation | By hand in the app |
| E02-REQ-04 | Press Stop during an answer | Codex stops within two seconds, the text received so far stays, and the tab says "Stopped" | By hand in the app |
| E02-REQ-04 | Press Stop while Codex runs `sleep 300` | The turn ends, and the `sleep` process is gone | By hand in the app |
| E02-REQ-04, too late | Press Stop at the moment the answer ends | No error shows, and the next message works | Self-check |
| E02-REQ-05 | After Stop, ask for a word given before | Codex answers with the word; the old answer does not go on | By hand in the app |
| E02-REQ-06 | While Codex counts to 150, send "Stop counting and write BANANA" | The message shows at once, and the same turn ends with BANANA | By hand in the app |
| E02-REQ-06 | Send a message at the moment the turn ends | It is not lost: it starts a new turn in the same conversation | Self-check |
| E02-REQ-06, refused | Codex refuses the added message | The message is back in the input, and the tab shows the reason | Self-check |
| E02-REQ-07 | End the tab's Codex process during a turn | The tab shows a reason, says "Stopped", and keeps the text received so far | By hand in the app |
| E02-REQ-07 | Then send a message in that tab | Codex starts again and continues the same conversation | By hand in the app |
| E02-REQ-07, cannot start | Make Codex unavailable, then send a message | The tab names the problem, and the message is back in the input | By hand in the app |
| E02-REQ-07, network | Turn the network off during a turn | The tab shows one message about the problem, not one for each retry; after the network is back, a new message works | By hand in the app |
| E02-REQ-07, sign-out | Sign out of one Codex account, then send a message under each account | The first tab shows Codex's reason; the other account works | By hand in the app |
| E02-REQ-16 (OKR-1) | Remove today's line from a test copy of `days.txt`, then send two messages in a Codex tab | Today's date is in the file once | By hand in the app |
| Permissions | Ask Codex to change a file in the project, then one outside it | The first works without a question; the second is refused, as today | By hand in the app |
| Unexpected question | Codex sends a request that needs an answer from AgentPier | AgentPier refuses it, and the turn goes on or ends; it does not hang | Self-check |
| Suggestions in Claude | Use a Claude tab beside a working Codex tab | Claude's live text, approvals and suggested replies work as before | By hand in the app |
| Conversation gone | Move the conversation file away, then send a message | As in "Conversations continue": the reason, a new chat, and the message back in the input | By hand in the app |
| INV-1 | Send a made-up word, quit, then search `preferences.json` and `sessions.json` in `~/.config/session-composer/` for it | No match | By hand |
| INV-3 | Compare a checksum of each account's `config.toml` before and after a session with another model | The files are the same | By hand |
| INV-4 | Force-quit while Codex runs a command, reopen | The tab is back and says "Stopped"; no Codex process or command from before is left | By hand |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent codex` | The installer finishes, and the launcher window of the new build opens with Codex chosen | By hand |
| INV-7 | Reopen a Codex tab and wait one minute without sending | No turn starts, and the conversation file does not change | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added from recorded Codex messages. The recordings hold made-up text only.

Verify: Reopen an older Codex conversation, ask for a long answer, watch it appear word by word, add a message halfway, press Stop, then continue.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-codex-parity/epic-codex-parity.md, section Requirements
- prd — _bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md, section E02: Codex parity
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-1740 (04 Codex Conversation & Terminal)
- research — _bmad-output/initiative-desktop-app/research-desktop-ux.md, section Technology

## Notes

- Decision: 2026-12-26 — After a lost connection, the next message starts Codex again. Figma does not draw this case.
- Decision: 2026-12-26 — Permissions and the permission note stay as they are until "Codex asks first".
- Decision: 2026-12-26 — A message that Codex refuses comes back to the input.
- Checked: one trial on 2026-12-26 with codex-cli 0.180.0, outside the app. A conversation from `codex exec` continued and knew its word. Text came in small steps. A message joined the running turn. Stop worked at once, and the conversation went on. A missing conversation gave a clear error.
- Checked: in the same trial, Codex ended within a second when its input closed during a turn. Whether a command it runs ends too was not tried.
- Risk to check early: the interface is marked experimental, so a Codex update may change it.
