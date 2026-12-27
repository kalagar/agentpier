---
title: "Terminals move into side panel tabs"
ticket: 1
status: built
interactive: true
review: "medium"
baseline_revision: "7fdf84d9bf092575393823cd9a0cd35493accd3d"
---

# Result

Each chat owns a row of terminals in the side panel. Main tabs are only chats.
`origin/main` up to `1c362e8` (new window header, Inter font) is merged into the branch.

## How it was checked

- **Self-check:** `composer/.build/debug/AgentPier --self-check` on the final code, exit 0. The cases of this story are in `SelfCheckSidePanel.swift`.
- **Live:** the real app in a scratch copy with its own home folder and stub agents. A driver inside that copy sent keys and clicks and read the state. The driver is not in the repository.
- **Live, after the merge:** checked again: opening, closing with a running command, showing and hiding, cursor, both zoom levels, missing folder, and clicks on both rows. The other live rows below ran before the merge. The merge did not change the code behind them.

## Verification & AC Proof

All source files are in `composer/Sources/AgentPier/Workspace/`.

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| E07-REQ-01 | `SidePanel.swift:356` | Live: click "+" | The menu names Terminal, the only type built so far |
| E07-REQ-01, empty panel | `SidePanel.swift:118` | Live: panel of a chat without tabs | "Open beside this chat" with Terminal |
| E07-REQ-02 | `WorkspaceController.swift:263` | Live: menu with Return and with a click | A new selected terminal |
| E07-REQ-03 | `SessionStore.swift:17` | Live: five, then ten terminals | Each has its own shell |
| E07-REQ-04 | `SidePanel.swift:147` | Live: five terminals | One row |
| E07-REQ-05 | `SidePanel.swift:228` | Live: ten tabs at 280 points, 100% and 200% | The row scrolls to the selected tab; "+" stays in view |
| E07-REQ-06 | `SessionStore.swift:178` | Self-check; live: close the middle, first and last tab | Only that tab goes; its right neighbour is selected, else the left |
| E07-REQ-06, ⌘W | `WorkspaceController.swift:253` | Live: cursor in the terminal, on a tab, in the message box | Closes the terminal, the tab with the ring, the chat |
| E07-REQ-06, shell ends | `WorkspaceController.swift:291` | Self-check; live: `exit` | The tab closes without a question; the neighbour is selected |
| E07-REQ-07 | `WorkspaceView.swift:318` | Live: "+" menu, empty page, ⌘K | The first two offer only chats; "New terminal" opens one in the panel |
| E07-REQ-08 | `SidePanel.swift:147` | Live: switch chats | Only the tabs of the selected chat show |
| E07-REQ-08, selected tab | `SessionStore.swift:170` | Self-check; live: return, force-quit and reopen | The same tab is selected |
| E07-REQ-09 | `SessionStore.swift:17` | Live: command in chat A, chat B selected | The command ran to its end |
| E07-REQ-09, panel hidden | `SessionStore.swift:17` | Live: ⌘J twice during a command | The command ran to its end |
| E07-REQ-10 | `SessionStore.swift:396` | Self-check; live: close a chat with two idle terminals | No question; both shell processes ended |
| E07-REQ-11 | `WorkspaceController.swift:284` | Live: `sleep 60`, close the tab and the chat, cancel | Both questions name `sleep`; it runs on |
| E07-REQ-11, idle | `ShellJob.swift:9` | Self-check with a real zsh; live | No question |
| E07-REQ-11, project | `WorkspaceController.swift:181` | Live: remove the project | "sleep is still running and will stop." |
| E07-REQ-12 | `WorkspaceController.swift:484` | Self-check; live: `kill -9` and reopen | Same tabs and order, fresh shells |
| E07-REQ-12, ⇧⌘T | `WorkspaceController.swift:432` | Self-check; live | The chat is back with two terminals |
| E07-REQ-20 | `SidePanel.swift:76` | Live: `pwd` | The project folder |
| E07-REQ-20, folder missing | `SidePanel.swift:448` | Self-check; live | "Folder not found", no shell; Try Again opens one once the folder is back |
| E07-REQ-21 | `WorkspaceController.swift:518` | Self-check; live | "side panel tabs restored 3, failed 1" |
| E07-REQ-24 | `SavedState.swift:51` | Self-check; live with a file in the old form | Terminals are beside the last selected chat, or a new one |
| E07-REQ-24, terminal in front | `SavedState.swift:51` | Self-check | The nearest chat before it is selected, else the next one |
| E07-REQ-24, going back | `SavedState.swift:83` | Live: the version before this story opens the new file | Chats open; the file is not set aside |
| E07-REQ-25 | `WorkspaceController.swift:263` | Self-check; live | A new chat with a terminal; the cursor is in it |
| E07-REQ-27 | `WorkspaceController.swift:263` | Live: ⌘T with the panel hidden, also right after a start | The panel shows; the cursor is in the new terminal |
| Quit, unchanged | `WorkspaceController.swift:600` | Live: `sleep 60`, close the window | The app quits without a question; `sleep` ended |
| Unused chat | `SessionStore.swift:40` | Self-check for Esc and a past conversation; live for Esc | The chat and its terminal stay |
| Cursor | `SidePanel.swift:23` | Live: select another chat and project | The cursor is in the message box |
| OKR-1 | `SidePanel.swift:147` | Live: chat and its terminal side by side | Works; the epic measures the effect later |
| OKR-2 | `WorkspaceController.swift:484` | Live: restart after `kill -9` | All tabs came back; the log counts them |
| INV-1 | `SavedState.swift:89` | Live: type a made-up word, end the app, search `.config` | No match |
| INV-4 | `WorkspaceController.swift:353` | Live | Return and Esc cancel the question |
| INV-5 | - | `./install.sh --yes --home <temp>`; launcher from a `--no-install` build before the merge, from the debug build after it | Exit 0; the launcher opens |
| INV-6 | `SidePanel.swift:76` | Live: `pwd` | The folder of the chat |
| INV-7 | `WorkspaceController.swift:484` | Live: reopen after `kill -9` during `sleep 60` | No command ran and no message was sent |
| Risk: real saved state | `SavedState.swift:51` | Live: start with a copy of the real files, then delete the copy | Same tabs, order and selection. The file had no terminals |

## Review

Level medium, one independent reviewer, before `main` was merged. Coverage was complete. Verdict: no high-severity defects. All three findings were confirmed and fixed; none was rejected.

1. **Medium:** ⌘W closed the tab in front, not the one with the focus ring. It now closes the one with the ring.
2. **Low:** a missing folder left a request that could move the cursor into a terminal later.
3. **Low:** the panel's Hide button was disabled without a project.

Found while checking after the review, and fixed. No second review covered these fixes or the merge:

- **Already on `main`:** with an unstarted chat in front, the main tabs and the button for the panel ignored clicks. The background of the new-chat page took them. `SelfCheckHeader.swift` now covers it.
- **From this story:** the first ⌘J after a start did not put the cursor in the terminal.

## Rulings

- Ruling: after old terminal tabs were moved, the panel shows once - so they do not seem lost - the panel is open at one start.
- Ruling: the questions stay standard macOS alerts - all others are - they do not look like Figma's drawn dialog.
- Ruling: "Close this chat?" also replaces "Close this session?" for a working agent - one text for one action - a changed label.
- Ruling: background and stopped jobs count as running commands - closing ends them too - one more question.
- Ruling: a script shows its own name, else its interpreter - it is what the user typed - a few names are generic.
- Ruling: a terminal in a missing folder starts by itself when the folder is back - the user already asked for it - a shell starts without a click.
- Ruling: ⌘W closes the tab with the ring without selecting it first - moving with Tab must not change the tab in front - the tab that closes is not the one whose content shows.

## For the next tab types

- `SideTab` owns a tab and its content. `SideTabTypes` lists the types for the "+" menu and the empty panel.
- `SavedSideTab.type` is the saved name. An unknown name counts as failed; the file is not set aside.

## Known limits

- Pressing ⌘J twice within about 0.25 s leaves the panel hidden. Not compared with the version before.
- `docs/screenshots/terminal.png` and `terminal-panel.png` still show the old panel.
- NOT VERIFIED: VoiceOver, and dragging the launcher window by its background after the click fix.
