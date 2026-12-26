---
title: "Everything comes back"
ticket: 2
status: built
baseline_revision: "0701b59e7db3247887f79f4184c8a7b59912ef2c"
interactive: true
review: "medium"
---

# Everything comes back: result

All projects, tabs and unsent text come back after a quit, a closed window or a force-quit.

## How it was tested

- A debug build of the same source ran with its own app ID and home folder. A small test driver, not in the repository, sent key events to it and read its tabs.
- The copy stayed in the background, so it never became the key window. Shortcuts in the menu (Cmd-N, Cmd-T, Cmd-Q, Shift-Cmd-T) ran as key events. Cmd-W, Cmd-Return, the choice of account and model, folder selection, closing the window and removing a project ran by calling the app's own functions.
- Seven real agent messages were sent for the first commit: four to Claude (Haiku), two to Codex through the app and one to Codex directly. Quitting after the last agent took eleven more to Claude (Haiku), five of them to measure its events.

## Verification & AC Proof

Paths are under `composer/Sources/AgentPier/`.

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| E01-REQ-07 | `Workspace/WorkspaceController.swift:223` | Force-quit with two projects, unstarted, terminal and started tabs; reopen. A project without tabs: self-check only | Same projects, order and front tabs; model and effort kept; new shell process |
| E01-REQ-08 | `Workspace/SessionStore.swift:190` | Force-quit with text in two tabs | Both texts back in their tabs |
| E01-REQ-22 | `Workspace/SessionStore.swift:190` | Type, wait about 1 s, force-quit; type and quit after 0.1 s | Text back both times |
| E01-REQ-22, sent text | `Workspace/SessionStore.swift:366` | Watch `drafts.json` while a first message is sent | Claude and Codex: the message was in the transcript before it left the file |
| E01-REQ-13 | `Workspace/SavedState.swift:89` | Invalid `sessions.json`; the same in a read-only folder | Opens empty, file renamed; read-only: file untouched and a message says that nothing is saved |
| E01-REQ-18 | `Workspace/SessionStore.swift:344` | Remove `claude-personal` from the test `accounts.json`, reopen, send; put it back, reopen | Chat shows its messages and names the account; nothing ran; usable again afterwards |
| E01-REQ-19 | `Workspace/WorkspaceController.swift:137` | Close a chat, then an unstarted tab with text; Shift-Cmd-T twice | No warning; both back in their project with conversation and text, at the end of the row |
| E01-REQ-20 (OKR-2) | `Workspace/DaysLog.swift:29` | Read `restores.txt` | `restored 6, failed 0`; with the account missing `restored 3, failed 3` |
| Close the window | `App/AppDelegate.swift:42` | Close with idle tabs and text; close while Claude works | Quits without a question and everything returns; app and agent keep running |
| Last agent finishes | `Workspace/WorkspaceController.swift` (`quitWhenDone`) | Window closed with two Claude agents, one finishing first; one agent with a queued message; window reopened and minimized before the end; Settings open | Quits about 3 s after the last agent, without a question; stays open in the last two cases; closing Settings then quits |
| Agent waits for an answer | `App/AppDelegate.swift` | Close the window while Claude asks a question | App still running after 7 s, question still there; answered after reopening |
| Remove a project | `Workspace/WorkspaceController.swift:100` | Remove one with unsent text | Warns and counts the texts, those of closed tabs too |
| Older version | `Workspace/SavedState.swift:34` | Open the state with the build of 93418bc, then with the new one | Old build lists all three started chats; the new one then still has the unstarted tabs with text |
| INV-1 | `Workspace/SavedState.swift` | Search `preferences.json` and `sessions.json` for the typed text | No match |
| INV-4 | `Workspace/SessionStore.swift` | Force-quit after sending to Claude, twice | Same tabs return |
| INV-5 | none | Sandboxed installer; new build with `--agent claude` under a test app ID | Installer finishes; launcher window opens |
| INV-6 | `Workspace/WorkspaceController.swift` | Compare the Claude process with its tab | Folder and account match. Work account and Codex: NOT VERIFIED |

NOT VERIFIED:

- Cmd-W, Cmd-Return and mouse clicks in the restored window.
- A force-quit in the seconds between sending a first message and the first answer. The rule is covered by the self-check and by the timing above.
- Quitting by itself with a Codex agent, with an agent that fails, or with a sign-in window open.

## Rulings

- The app waits 3 s after the last agent before it quits. A queued message starts its turn in that time: Claude sent `init` 75 ms after the `result`, but `message_start` only after 1 s, so `init` now marks the tab as working. Counting messages would not work, because Claude can answer several queued messages in one turn.
- Text is saved within 0.8 s of the first change, also during typing, because the ticket allows a crash to lose at most one second.
- A tab counts as failed in the log if its account or folder is missing or its conversation is gone.
- If saving fails, quitting still warns about unsent text. The ticket removes that warning because the text is saved, which is not true in this case.
- Restored tabs no longer take the keyboard while hidden, and the cursor starts after a restored text. Otherwise the first key went to a hidden tab or replaced the text.
- After an older version has written `sessions.json`, terminal tabs and projects without a chat or text are gone. That version drops what it does not know.

## Review

Medium: one independent reviewer, no coverage gaps. The later addition, quitting after the last agent, was tested but not reviewed independently. Fixed: no warning when saving fails, text not counted when a project is removed, a missing account hidden by "conversation no longer available".

Not changed:

- A draft in a chat whose conversation is gone is shown but cannot be edited: story 3 offers the new chat there.
- Closing the window while it is minimized does not quit an idle app. AppKit does not count it as the last window. Seen only by calling the close function directly.
