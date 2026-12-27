---
epic: epic-codex-parity
date: 2026-12-27
verdict: rejected
criteria: declared
headless: false
---

# Codex parity: retrospective

**Machine verdict: not accepted yet.** Live answers and approvals work with real Codex. Two of the "Done when" points have no evidence: two Codex accounts side by side, and the launcher starting Codex. The verdict can change once both are checked, or if Mansour decides otherwise.

## Epic summary

The epic makes a Codex tab work like a Claude tab: live text, and a question before Codex goes beyond the project's limits. Criteria: [epic file](epic-codex-parity.md).

| Ticket | Status | Range | Notes |
|---|---|---|---|
| 2.1 [Codex answers live](tickets/story-codex-answers-live.md) ([plan](tickets/story-codex-answers-live-result.md)) | done | `4130dda..5d86cfd` | The range ends at the ticket's accept commit. It also holds six documentation commits of other epics, which were left out |
| 2.2 [Codex asks first](tickets/story-codex-asks-first.md) ([plan](tickets/story-codex-asks-first-result.md)) | done | `def56e5..7c05559` | None |

- **Unfinished tickets:** none. **Still at `built`:** none.
- **Coverage (`tickets.py trace`):** all 16 requirements and 7 invariants are claimed, OKR-1 (days in a row) is mapped, and both plans are linked. Coverage here means claimed by a ticket, not proven.
- **Between the tickets:** ticket 1.4 (suggested replies, pull request 4) landed after 2.1 and before 2.2. The story of 2.1 names 1.4 as a predecessor, so the order was changed. No defect was traced to this.
- **Evidence read:** epic, both stories, both plans, both diffs, ticket 1.4's diff as context, the final code, the app's state files, and this session's log for 2.2.
- **Missing:** session logs of 2.1 were not read, so its process lessons come from its plan only. There are no run folders and no companions. Mansour named no concerns before the analysis.

## Findings

"Confirmed" means checked again in the final code or in a run. "Reported" means a reviewer traced it in the code and it was not checked a second time. Paths are below [composer/Sources/AgentPier](../../../../composer/Sources/AgentPier).

### Evidence for the hand tests

| # | Finding | Source | Disposition |
|---|---|---|---|
| F1 | **The hand test of 2.2 on the installed build left no trace.** The build was installed at 00:24:41. "All worked" came at 00:25:17, about 36 seconds later. The app writes a line to `restores.txt` at every workspace start, and the last one is from 26 December, 22:23:06. `days.txt` has no line for 27 December, although every sent message adds the date. Either the test ran in a way that these files do not show, or it did not happen in this build | File times in `~/.config/session-composer`; `Workspace/WorkspaceController.swift:299`; `Workspace/SessionStore.swift:451`; commit `6c2baef` | Fix now |
| F2 | **The second Codex account cannot have been used under its preset folder.** `~/.codex-work` does not exist on this Mac, and the app's preferences name no other folder. The plan of 2.2 records "folder and account in a tab of the second Codex account" as working | `config/presets.json` (`codex-work`); plan of 2.2, Verification Results | Fix now |
| F3 | **The plan states more than Mansour said.** Mansour wrote "all worked". Claude recorded this as six named checks, taken from its own list of suggestions | Session log of 2.2; commit `6c2baef` | Fix now |
| F4 | The hand test of 2.1 has the same gap: no app start is logged after 22:23, and its code was committed at 23:03. This is weaker evidence, because a build can be tested before it is committed | `restores.txt`; commits `638d39d`, `4541055` | Fix now, with F1 |

### Boundary between 2.1 and 2.2

| # | Finding | Source | Disposition |
|---|---|---|---|
| F5 | **An open card does not count as work.** A question stays open after its turn, and a subagent's approval can outlive the main turn. `isWorking` looks at `busy` only, although its comment includes agents that wait. With the window closed, the app then quits after 3 seconds and the card is lost. Closing the tab or quitting gives no warning. A run with real Codex showed the state: turn over, `busy` false, one card open | Confirmed: `Workspace/WorkspaceController.swift:59`, `:71`, `:164`; run "question" | Fix now |
| F6 | **No Stop for a subagent after the main turn.** `interrupt()` returns when `busy` is false, and the Stop button is hidden. After Allow, the subagent works without "Working…" and without Stop | Confirmed in code: `Workspace/CodexChat.swift:162`, `:240`; `Workspace/ChatView.swift:160` | Fix now, with F5 |
| F7 | **A lost process is silent if only a card was open.** The card goes away without a reason | Confirmed in code: `Workspace/CodexChat.swift:433-438` | Fix now, with F5 |
| F8 | **A failed turn shows as "Finished"** in a background tab, because only an interrupted turn sets `stopped`. The reason does show inside the chat | Confirmed in code: `Workspace/CodexChat.swift:686-698`; `Workspace/TabState.swift:6` | Fix now |

### Approval card

| # | Finding | Source | Disposition |
|---|---|---|---|
| F9 | **The next card can be allowed unread.** With two requests waiting, the second card appears at once in the same place. Only a held key is ignored, so a double click or a second Return allows it | Confirmed in code: `Workspace/ChatView.swift:191-198` | Fix now |
| F10 | **A file change can be swapped under an open card.** The update keeps the card's id, so a press meant for the old content allows the new one. The plan says that Allow grants only what the card showed | Confirmed in code: `Workspace/CodexChat.swift:543`, `:186` | Fix now, with F9 |
| F11 | **Typing an answer can lose text.** With the choice "Tea", typing "Tea with milk" empties the field at "Tea". Older than the epic, but now also used for Codex | Confirmed in code: `Workspace/ChatView.swift:555` | Fix now |
| F12 | A half-typed answer is lost when the card closes | Reported: `Workspace/ChatView.swift:491` | Defer |
| F13 | Claude's card does not show every input, for example `replace_all` of an edit. Older than the epic, but the new comment says that everything can be read | Confirmed: `Workspace/ClaudeChat.swift:47-55`; same rule in `4130dda` | Defer |
| F14 | A long card shows that it goes on only by a short flash of the scroll bar | Confirmed in code: `Workspace/ChatView.swift:390-398` | Defer |
| F15 | Some blank characters outside Unicode's control and format groups are not shown as codes | Confirmed in code: `Workspace/ChatView.swift:454-467` | Defer |
| F16 | An open question hides a later approval | [Plan of 2.2](tickets/story-codex-asks-first-result.md), triage 3 | Accept: decided there, nothing runs |
| F17 | "Always Allow" is sent although Codex does not list it | Plan of 2.2, Code Map: measured with Codex 0.180.0, it works | Accept |

### Process and connection

| # | Finding | Source | Disposition |
|---|---|---|---|
| F18 | Stop shows "Stopped" before Codex has ended. If Codex ignores the closed input, a command could run up to about 5.5 seconds. Measured behaviour is an end within 0.4 seconds | Code: `Workspace/CodexChat.swift:171`, `:338-348`; plan of 2.1, triage 4 | Defer |
| F19 | If Codex must be killed the hard way, its command goes on and no record is left to clean it up | Reported: `Workspace/CodexChat.swift:346`; `Workspace/AgentRecords.swift:24-31` | Defer |
| F20 | If another program keeps Codex's output open, the tab can stay on "Working…" | Reported: `Workspace/CodexChat.swift:404-440` | Defer |
| F21 | Writing a very long message to a Codex that does not read can block the whole app | Reported: `Workspace/CodexChat.swift:331` | Defer |
| F22 | An exported `CODEX_HOME` would move the default Codex tab to another account. It is not set in Mansour's login shell. Older than the epic | Confirmed: `Agents/Agent.swift:154-160` | Defer |
| F23 | The folder in Codex's reply is not compared with the tab's folder. In the runs, the card named the right folder | Code: `Workspace/CodexChat.swift:563`; run "ask" | Defer |
| F24 | Whether an open tab notices a new sign-in is not known | Reported: `Workspace/WorkspaceController.swift:347` | Defer |
| F25 | Rare message shapes: a question with unreadable choices, a turn reply without an id, a saved question without text | Reported: `Workspace/CodexChat.swift:604`, `:846`; `Workspace/SessionHistory.swift:88` | Defer |

### Self-check

| # | Finding | Source | Disposition |
|---|---|---|---|
| F26 | Three checks that protect approvals are missing or cannot fail: each rule that hides Always Allow by itself, no reply to a withdrawn request, and a normal message sent while an approval is open. The last one worked in the run "ask" | Reported: `Workspace/SessionHistory.swift:1003`, `:1098`, `:1083-1169` | Fix now |
| F27 | No self-check covers the way from a tab's account, model and conversation to the Codex process, or "Needs you" through the tab | Reported: `Workspace/WorkspaceController.swift:233-238`; `Workspace/SessionStore.swift:60` | Fix now, with F26 |
| F28 | Smaller gaps: the forced end of Codex, the 8,000-character split, Claude's file cards | Reported: `Workspace/CodexChat.swift:338`; `Workspace/ChatView.swift:470`; `Workspace/ClaudeChat.swift:74` | Defer |

### Whole-epic views

- **Size (F29, fix now):** `SessionHistory.swift` grew from 659 to 1,298 lines. About 1,130 of them are the self-check, and `checkCodex` alone has about 555. The parser that gives the file its name is about 165 lines. The self-check needs its own file.
- **Size (F30, defer):** `CodexChat.swift` grew from 271 to 977 lines. It holds two separate parts: the conversation (about 710 lines) and `CodexRequest` (about 260 lines), which can move out unchanged.
- **Duplication (F31, defer):** `ClaudeChat` and `CodexChat` each have their own process start, pipes and line reader (`Workspace/ClaudeChat.swift:112-160`, `:210-235`; `Workspace/CodexChat.swift:351-424`). The plan of 2.1 chose this so that Claude would not change. The Copilot epic would add a third copy, so that is the time to share it.
- **Architecture (F32, defer):** the shared types sit in provider files: `AgentChat` in `CodexChat.swift`, `ChatItem` and `ApprovalRequest` in `ClaudeChat.swift`. No new dependency was added. No dependency tool was run; this comes from reading the files.
- **Pattern divergence:** the diff has no raw hex colours, as [AGENTS.md](../../../../AGENTS.md) asks. Nothing else was found.
- **Requirements against the code:** no requirement was dropped. F5 to F7 limit "Wait for an answer" (E02-REQ-10) and "Connection lost" (E02-REQ-07).

## Behavior verification

**Commands on the merged code, 2026-12-27:** `swift build`, `--self-check`, `build.sh --no-install` and `install.sh` in a temporary home pass. The installed app is the same binary as this build.

**Merged `CodexChat` with real Codex 0.180.0.** A scratch copy of the code drove the class directly, without the window:

| Run | Observed |
|---|---|
| live | The text grew in 63 steps up to 150 characters. A message joined the running turn. Stop took effect at once. The next message still knew the word from the start |
| ask | The card showed command and folder, and the file did not exist. Deny: no file. Allow: file. Third time: a new card. A message with a card open left the card. Stop took the card away, and there was no file |
| old | A conversation made by `codex exec` went on with its word and its id. The card appeared, and Deny prevented the download |
| question | The card appeared and stayed after the turn, with `busy` false (F5) |

- In an earlier "old" run, the exact `curl` command was blocked before any card, and Codex named a system rule. This fits the rule that Mansour's own hooks come first.
- `config.toml` and the rules were unchanged.
- **Not run here:** the window, keys and look, a Claude tab, a restart of the app, two Codex accounts, and the launcher.

## Previous-retro follow-through

Nothing to follow through on: the previous epic, epic-projects-and-tabs, has no retrospective file.

## Action items

All are proposals. Nothing has been applied.

| # | Action | Kind | Owner |
|---|---|---|---|
| A1 | Say how the hand tests of 2.1 and 2.2 were done. If they were not done in the installed build, repeat the six points of 2.2 and the five of 2.1, then correct both plans (F1 to F4) | Verification | Mansour |
| A2 | Set up the second Codex account and use both side by side. Or change the "Done when" point if one account is enough (F2) | Verification or spec reconciliation | Mansour; Sofia for the epic text |
| A3 | Start AgentPier from the launcher with Codex chosen and start a session. The plan of 2.1 lists this as not verified | Verification | Mansour |
| A4 | Count an open card and a running subagent as work: for quitting, closing, Stop and a lost process. Show a failed turn as stopped (F5 to F8) | Remediation | Amelia |
| A5 | Allow only what was read: ignore Allow for a moment after a card appears or changes, and give a changed file card a new id (F9, F10) | Remediation | Amelia |
| A6 | Keep typed answers apart from the choices (F11) | Remediation | Amelia |
| A7 | Add the missing approval and tab checks, and move the self-check to its own file (F26, F27, F29) | Remediation | Amelia |
| A8 | Process: record a hand test in the tester's own words, and compare it with `restores.txt` and `days.txt` first. Do not turn "all worked" into a list (F3) | Process | Amelia |
| A9 | Process: use the adversarial, edge-case and verification lenses for tickets with high risk. 2.2 was high risk and had the quick lens only; it did not report F5 to F10 | Process | Amelia |

## Decision records

Proposed, not approved and not written. No existing `adr-*.md` covers them.

1. **One Codex app-server process for each tab, ended by Stop.** The interface is marked experimental, and Stop ends Codex because an interrupted turn leaves its command running. Source: plan of 2.1, Design Notes; commit `638d39d`.
2. **Refuse what the card cannot show, and never send a lasting rule.** Always Allow ends with the Codex process, because a lasting rule would change Codex's own settings (INV-3). Source: plan of 2.2, Boundaries; commit `61ec42a`.

## Acceptance verdict

**Rejected**, on declared criteria. This is the machine verdict. No human decision has been made, and Mansour can override it.

| Done when | Result | Evidence |
|---|---|---|
| Live text and an approval in a Claude and a Codex tab | Met | Codex: runs "live" and "ask". Claude: the builder's test in a copy of the app, plan of 2.2 |
| A denied command does not run | Met | Runs "ask" and "old" |
| An older conversation continues after a restart, and nothing runs before Return | Mostly met | Run "old"; restart in the builder's tests. "Nothing runs" was watched for 4 seconds, not a minute |
| Both Codex accounts work side by side | **Not shown** | F2 |
| Ten working days in a row are possible | Not measured | `days.txt` has one day. F5 does not prevent it |
| The launcher and installer still work | **Half shown** | The installer passes and the launcher window opened. Starting Codex from it was not checked |

To accept: A2 and A3 done, and A1 answered. F5 to F11 can then stay as tracked open items.

## Open questions

- How were the hand tests done, given that the installed app logged no start? The answer decides how much of both plans' "By Mansour" sections still counts.
- Is a second Codex account still planned? If not, the epic's criterion should change.
- Which of the two decision records should be written?
