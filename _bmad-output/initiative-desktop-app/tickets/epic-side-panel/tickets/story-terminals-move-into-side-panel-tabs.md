---
id: 1
type: story
title: "Terminals move into side panel tabs"
parent: epic-side-panel
covers: ["E07-REQ-01", "E07-REQ-02", "E07-REQ-03", "E07-REQ-04", "E07-REQ-05", "E07-REQ-06", "E07-REQ-07", "E07-REQ-08", "E07-REQ-09", "E07-REQ-10", "E07-REQ-11", "E07-REQ-12", "E07-REQ-21", "E07-REQ-20", "E07-REQ-27", "E07-REQ-25", "E07-REQ-24"]
okrs: ["OKR-1", "OKR-2"]
invariants: ["INV-1", "INV-4", "INV-5", "INV-6", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-side-panel/epic-side-panel.md", "_bmad-output/initiative-desktop-app/tickets/epic-side-panel/prd-epic-side-panel/prd-epic-side-panel.md", "_bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md"]
after: ["1.2", "3.2"]
refined: true
hitl: false
risk: high
---

# Terminals move into side panel tabs

## Description

Terminals leave the main area and open as tabs in the right side panel. Each chat has its own row of these tabs. Today a terminal is a main tab, and the panel holds one more terminal for the whole project.

- **Open and close:** "+" in the panel asks for the type. This story brings the type terminal; later stories add the others.
- **Any number:** the row scrolls when the tabs no longer fit.
- **Per chat:** selecting another chat swaps the row. Terminals of the other chat run on.
- **Main area:** its "+" menu and its empty page offer only chats. ⌘T and "New terminal" in ⌘K open a terminal in the panel.
- **After a restart:** the tabs come back with their chat, each with a fresh shell.

## Requirements

- **E07-REQ-01 — Choose a type:** WHEN Mansour clicks "+" in the side panel, AgentPier shall show a menu of the tab types side chat, terminal, changes, browser and MCP.
- **E07-REQ-02 — Open:** WHEN Mansour chooses a type, AgentPier shall open a new side panel tab of that type.
- **E07-REQ-03 — Any number:** AgentPier shall allow any number of side panel tabs of each type.
- **E07-REQ-04 — Mixed row:** AgentPier shall show side panel tabs of all types in one row.
- **E07-REQ-05 — Scroll:** WHILE the side panel tabs do not fit the width of the side panel, AgentPier shall let Mansour scroll their row.
- **E07-REQ-06 — Close:** WHEN Mansour closes a side panel tab, AgentPier shall remove that tab from the row.
- **E07-REQ-07 — Terminals only here:** AgentPier shall open each new terminal as a side panel tab.
- **E07-REQ-08 — Own row:** WHEN Mansour selects a main chat, AgentPier shall show only the side panel tabs of that chat.
- **E07-REQ-09 — Keeps running:** WHILE a terminal belongs to a chat that is not selected, AgentPier shall keep that terminal running.
- **E07-REQ-10 — Closed with the chat:** WHEN Mansour closes a main chat, AgentPier shall close the side panel tabs of that chat.
- **E07-REQ-11 — Warn first:** IF closing a tab or chat would end a running terminal command, THEN AgentPier shall ask for confirmation.
- **E07-REQ-12 (OKR-2) — Restore:** WHEN AgentPier opens, AgentPier shall restore the side panel tabs of each restored chat, except side chats.
- **E07-REQ-21 (OKR-2) — Restore count:** WHEN AgentPier opens, AgentPier shall log how many side panel tabs it restored and how many failed.
- **E07-REQ-20 — Terminal folder:** WHEN Mansour opens a terminal, AgentPier shall start their login shell in the folder in which the chat works.
- **E07-REQ-27 — Terminal shortcut:** WHEN Mansour presses ⌘T with a chat selected, AgentPier shall open a terminal in the side panel of that chat.
- **E07-REQ-25 — No chat open:** WHEN Mansour presses ⌘T in a project without an open chat, AgentPier shall open a new chat with a terminal in its side panel.
- **E07-REQ-24 — Old terminal tabs:** WHEN AgentPier finds a saved main terminal tab from an earlier version, AgentPier shall reopen it in the side panel of the last selected chat of that project, or of a new chat if the project has none.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-4` (Close is safe), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: ⌘J shows or hides the panel, and "Open in iTerm2" stays.
- Must not change: the sign-in to an account opens in its own window.
- IF the project folder is missing, THEN no terminal starts (E01-REQ-17).
- Must not change: closing the window or quitting asks nothing because of a running terminal command, and the command ends. After the last agent finishes behind a closed window, AgentPier still quits by itself.
- Must not change: selecting another project or chat does not move the cursor into a terminal.
- IF a chat without messages has side panel tabs, THEN it does not count as unused: opening a past conversation does not replace it, and Esc does not close it.
- Labels that name only a terminal, such as "Toggle Terminal Panel" and "Open a chat or a terminal in this project", change with the panel.
- Out: the tab types side chat, changes, browser and MCP.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E07-REQ-01, E07-REQ-02 | Click "+" in the panel and choose Terminal | A menu names the available types; a terminal opens as a new tab and is selected | By hand in the app |
| E07-REQ-01, empty panel | Show the panel of a chat without side panel tabs | The panel offers the available types | By hand in the app |
| E07-REQ-03, E07-REQ-04 | Open five terminals | Five tabs in one row, each with its own shell | By hand in the app |
| E07-REQ-05 | Open ten terminals in a panel at its smallest width, at 100% and 200% zoom | The row scrolls to the first and the last tab; "+" stays reachable | By hand in the app |
| E07-REQ-06 | Close the tab in the middle, then all others | Only the closed tab goes each time; at the end the panel offers the types | By hand in the app |
| E07-REQ-06, ⌘W | Press ⌘W with the cursor in a side panel terminal, then with it in the message box | First the side panel tab closes, then the chat | By hand in the app |
| E07-REQ-06, shell ends | Type `exit` in the selected terminal of three | Its tab closes without a question, and a neighbouring tab is selected | By hand in the app |
| E07-REQ-08, selected tab | Select the second of three terminals in chat A, go to chat B and return; then quit and reopen | The second terminal is selected both times | By hand in the app |
| E07-REQ-07 | Look at the "+" menu of the main tabs, the empty page of a project, and ⌘K | The first two offer only chats; "New terminal" in ⌘K opens one in the side panel | By hand in the app |
| E07-REQ-08, E07-REQ-09 | In chat A run `sleep 30; echo done`, select chat B, wait, return | B shows only its own tabs; A shows "done" | By hand in the app |
| E07-REQ-09, panel hidden | Run the same command and press ⌘J twice | The command runs to its end | By hand in the app |
| E07-REQ-10 | Close a chat with two idle terminals | No question; the chat and its terminals are gone, and no shell process is left | By hand in the app |
| E07-REQ-11 | Run `sleep 60`, close the tab, choose Cancel; then close the chat, choose Cancel | A question shows both times; after Cancel the command still runs | By hand in the app |
| E07-REQ-11, idle | Close a terminal that waits at its prompt | No question | By hand in the app |
| E07-REQ-11, project | Run `sleep 60` and remove the project | The question names the running command | By hand in the app |
| Quit, unchanged | Run `sleep 60` with no agent working and close the window | AgentPier quits without a question | By hand in the app |
| Unused chat | Press ⌘T in a project without a chat, run `sleep 60`, open a conversation under Earlier; repeat and press Esc in the message box | The chat and its terminal stay both times | By hand in the app |
| Cursor | Select another chat whose side panel shows a terminal | The cursor is not in the terminal | By hand in the app |
| E07-REQ-12, INV-4 | Two chats with two and three terminals; force-quit and reopen | Each chat has its tabs in the same order with fresh shells; no earlier command runs | By hand in the app |
| E07-REQ-12, ⇧⌘T | Close a chat with two terminals and press ⇧⌘T | The chat is back with two side panel tabs | By hand in the app |
| E07-REQ-21 | Restore saved tabs, one of them in a missing folder | The log names how many side panel tabs came back and how many failed | Self-check |
| E07-REQ-20, INV-6 | Open a terminal and run `pwd` | The folder in which the chat works | By hand in the app |
| E07-REQ-20, folder missing | Move the project folder away and open a terminal | No shell starts, and the panel says that the folder is missing | By hand in the app |
| E07-REQ-27 | Press ⌘T with a chat selected and the panel hidden | The panel shows with a new terminal, and the cursor is in it | By hand in the app |
| E07-REQ-25 | Press ⌘T in a project without an open chat | A new chat opens with a terminal beside it | By hand in the app |
| E07-REQ-24 | Load saved state of the current version with two main terminal tabs, once with a chat in the project and once without | The terminals are in the panel of the last selected chat, or of a new chat; no main terminal tab is left | Self-check |
| E07-REQ-24, terminal in front | Load saved state in which a terminal was the selected main tab | The nearest chat before it is selected and has the terminal; without one, the next chat | Self-check |
| E07-REQ-24, going back | Open the new saved state with the current version | It opens its chats and does not set the file aside as damaged | By hand in the app |
| INV-1 | Type a made-up word in a side panel terminal, quit, then search `~/.config/session-composer/` for it | No match | By hand |
| INV-7 | Restore a chat with terminals and wait | No message is sent, and no command runs | By hand in the app |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"` and open the launcher from a `--no-install` build | Both work as before | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added.

Verify: In a chat open three terminals, start a long command, switch to a second chat and back, then force-quit and reopen: the tabs are back, and the main area has no terminal.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/epic-side-panel.md, section Requirements
- prd — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/prd-epic-side-panel/prd-epic-side-panel.md, section Rules, edge cases and failure modes
- ux — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md, sections Tab row, New tab menu, Terminal, Closing and State patterns
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=61-2316 (04e Terminals)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=61-2539 (04f New Tab Menu)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=61-2855 (04g Empty)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=61-3138 (04l Close Running Terminal)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=63-3765 (12 Side Panel States)
- code decision — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/epic-projects-and-tabs.md, section Notes

## Notes

- Decision: 2026-12-27 — Without an open chat, ⌘T opens a new chat with a terminal. Closing a chat closes its side panel tabs, with a question if a command runs. Confirmed by Mansour.
- Decision: 2026-12-27 — After a restart a terminal is a fresh shell. ⌘W follows the keyboard. Confirmed by Mansour.
- Decision: 2026-12-27 — The design is final: frames 04e, 04f, 04g, 04l and 12. The UX file wins on behaviour and texts, Figma on the look. Approved by Mansour.
- Decision: 2026-12-27 — E07-REQ-01 names all types, but the menu lists a type once its story is built. In this story that is only the terminal.
- Decision: 2026-12-27 — On return to a chat and after a restart, its last selected side panel tab is selected. Showing or hiding the panel applies to the whole window, as today. Approved by Mansour.
- Decision: 2026-12-27 — ⌘K does not list side panel tabs. It lists chats and keeps "New terminal". Approved by Mansour.
- Decision: 2026-12-27 — When a shell ends, for example with `exit`, its tab closes. Approved by Mansour.
- Decision: 2026-12-27 — After ⌘T without an open chat, the cursor is in the new terminal. Approved by Mansour.
- Assumption: IF the saved state does not say which chat was selected, THEN the nearest chat before the terminal gets it.
- Checked in the code: opening a past conversation and Esc both remove an unused chat without the question of E07-REQ-11.
- Assumption: ⇧⌘T brings a closed chat back with its side panel tabs. A single closed side panel tab does not come back.
- Risk is high because the saved tabs change their form, and an error there loses tabs. Check beyond the cases: start with a copy of the real saved state of a full working day.
- Later: "Control MCP servers from a chat" (backlog) needs this story for its tab.
