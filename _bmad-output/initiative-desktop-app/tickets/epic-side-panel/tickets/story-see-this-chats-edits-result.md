---
title: "See this chat's edits"
ticket: 2
status: built
interactive: true
review: "medium"
baseline_revision: "13b164e68926110b1c5bf960a5b96d858e1b7a8a"
---

# Result

The side panel has a second type of tab, "Changes". It lists each file that the agent of the chat and its subagents edited, with the diffs.

## How it was checked

- **Self-check:** `composer/.build/debug/AgentPier --self-check` on the final code: "Self-check passed." The cases of this story are in `SelfCheckChanges.swift`. Each of 14 deliberate faults in the code made them fail.
- **Live:** the real app in a scratch copy with its own home folder. A driver inside that copy sent keys and clicks. The driver is not in the repository.
- **Agents in the live check:** stubs that replayed streams recorded on 2026-12-28 from the real Claude Code 2.1.358 and codex-cli 0.180.0, each with one subagent. The app itself did not run a signed-in agent.

## Verification & AC Proof

All source files are in `composer/Sources/AgentPier/Workspace/`.

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| E07-REQ-17 | `ChangesView.swift:51` | Live: replayed Claude and Codex edits, a changes tab in each chat | `a.txt` and `b.txt` changed, `c.txt` created, each with its counts and diff, as in frame 04h |
| E07-REQ-17, open tab | `ChangesView.swift:51` | Self-check; live: `b.txt` open during another edit | `d.txt` appeared without a click; `b.txt` stayed selected and kept its scroll position |
| E07-REQ-17, only this chat | `EditLog.swift:50` | Live: a file changed by hand, one by a command of the agent, one in a second chat | None of the three showed |
| E07-REQ-17, several edits | `EditLog.swift:78` | Self-check; live | One entry with both edits |
| E07-REQ-17, subagent | `EditLog.swift:29`, `:141`, `:171` | Self-check; live: during the turn and after a restart | Shows with its path and diff |
| E07-REQ-17, failed edit | `EditLog.swift:50` | Self-check: refused, stopped and unfinished edits | Not shown |
| E07-REQ-17, no diff | `ChangesView.swift:146` | Self-check | The path alone |
| E07-REQ-17, no edits | `ChangesView.swift:30` | Live | "No edits yet" |
| E07-REQ-17, unreadable | `ChangesView.swift:22` | Self-check; live: saved conversation removed before a restart | "Cannot read the edits" with Try Again |
| E07-REQ-17, after a restart | `SessionStore.swift:563` | Self-check; live: quit and reopen | The tab is back with the same files; a later edit was added once |
| Edit cards unchanged | `ToolCards.swift` | Self-check; live | The cards look as before |
| ⌘W | `SidePanel.swift:48`, `ChangesView.swift:42` | Live: focus after a click in the list, in diff text and in the message box; ⌘W with the tab focused | The tab closes and the chat stays; a click in the message box gives the focus back to the chat |
| ⌘W after dragging over diff text | `ChangesView.swift:42` | `NOT VERIFIED` | The scratch window lost the focus during the test |
| INV-5 | none changed | `./install.sh --yes --home <temporary folder>`; launcher from a `--no-install` build | Installer: exit 0. The launcher opened; a debug build of the same code shows its normal window. No session was started from it |
| OKR-1 | `WorkspaceController.swift:288` | Live: chat and its edits side by side | Works; the epic measures the effect later |

## Review

Medium: one independent reviewer, two passes. No high or medium findings, one low finding. Not covered by the reviewer: the match with Figma, which the live check covered.

- **Fixed:** a file moved onto one that was in the list could move the selection to another file and show "A" for a file that was there before. A new check failed before the fix and passes after it.
- **Rejected:** none.

## Rulings

- Claude Code keeps no diff for a subagent's edit. The diff comes from the call, so it has no line numbers. If a subagent overwrites a whole file, that edit adds no diff.
- The icon is an SF Symbol, as elsewhere in the app, and not Figma's Material icon.
- If Codex no longer has the conversation of a subagent, its edits are left out and the others show.
- If the earlier edits cannot be read but new ones exist, the new ones show below the line "The earlier edits could not be read."
- ⌘J does not move the cursor into a changes tab.
- `SelfCheck.swift`: the check of the message box failed at random, also without this story. It measured the height too early. It now waits for the box.
