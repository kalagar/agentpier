---
title: "Side panel: behaviour"
status: final
updated: "2026-12-27"
sources: ["../epic-side-panel.md", "../prd-epic-side-panel/prd-epic-side-panel.md", "../../../../../composer/Sources/AgentPier/DesignSystem/Theme.swift"]
---

# Side panel: behaviour

This file wins on behaviour and texts. [Figma](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=61-2316) wins on the look.

## Surfaces

| Surface | Reached from | Covers | Figma |
|---|---|---|---|
| Tab row | Always at the top of the open panel | E07-REQ-02 to E07-REQ-09, E07-REQ-12 | [04e](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=61-2316) |
| "+" menu | "+" in the tab row | E07-REQ-01 | [04f](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=61-2539) |
| Empty panel | A chat without side panel tabs | E07-REQ-01 | [04g](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=61-2855) |
| Terminal | "+", ⌘T, "New terminal" in ⌘K | E07-REQ-07, E07-REQ-20, E07-REQ-24, E07-REQ-25, E07-REQ-27 | [04e](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=61-2316) |
| Question before closing | Closing a tab, chat or project with a running command | E07-REQ-10, E07-REQ-11 | [04l](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=61-3138) |
| Changes | "+" | E07-REQ-17 | [04h](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=62-2946) |
| Browser | "+" | E07-REQ-18, E07-REQ-19 | [04i](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=62-3505), [04j](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=62-3768) |
| Side chat | "+" | E07-REQ-13 to E07-REQ-16, E07-REQ-22, E07-REQ-26 | [04k](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=62-3168) |
| MCP | "+", `/mcp` | Its own backlog story | [04m](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=62-3339) |

Without a screen: the restore count in the log (E07-REQ-21, story 7.1) and side chats staying out of Earlier (E07-REQ-23, story 7.4).

## Tab row

- The row replaces the fixed switch. It is level with the main tabs, 40 pt high.
- Side panel tabs are quieter than main tabs: no border, an icon and a short name. The selected tab is filled.
- The close button shows on the selected tab and on the tab under the pointer.
- "+" and the button that hides the panel stay at the right end. They never scroll away.
- WHILE the tabs do not fit, the row scrolls sideways and fades at each edge that hides more tabs.
- WHEN a tab opens or is selected, the row scrolls until that tab is fully visible.
- A new tab opens at the right end and is selected.
- On return to a chat and after a restart, its last selected tab is selected. Showing or hiding the panel applies to the whole window.
- WHEN the selected tab closes, the tab to its right is selected, or else the one to its left.

| Type | Name of the tab |
|---|---|
| Terminal | The running program, such as `npm`; otherwise the shell, such as `zsh` |
| Changes | Changes |
| Browser | The page's title; the address without a title; "New page" before the first address |
| Side chat | Side chat, then Side chat 2. Never the question, so that no prompt text is saved (INV-1) |
| MCP | MCP |

Long names are cut at the end. Hovering shows the full name and, for a terminal, its folder.

## New tab menu

- Order: Side Chat, Terminal, Changes, Browser, MCP Servers. Each type appears once its story is built.
- The menu always shows, also while Terminal is the only type.
- Side Chat is dimmed in a chat without messages. Hovering says: "Available after the first message."
- WHEN the panel has no tabs, it lists the same types under "Open beside this chat".

## Terminal

- ⌘K lists chats and "New terminal", not side panel tabs.
- The line below the tabs shows the folder and "Open in iTerm2", as today.
- WHEN a shell ends, for example with `exit`, its tab closes.
- After ⌘T the cursor is in the new terminal, also when ⌘T opened a new chat.
- Selecting another chat or project never moves the cursor into a terminal.

## Changes

- At the top: how many files, and all added and removed lines.
- Below: the files. Clicking one shows its diff. The first is selected at the start.
- Edits by the agent's subagents count too.
- A new edit appears by itself. It does not change which file is selected or where Mansour has scrolled.
- Nothing can be edited or reverted here.

## Browser

- A new tab starts with the cursor in the address field.
- An address without `http://` or `https://` works. `localhost` and addresses with a port use `http`, others use `https`.
- Back, forward and reload stand before the address. WHILE a page loads, reload becomes stop.
- The button after the address opens the page in the default browser.
- IF a page cannot be loaded, THEN the address stays, and the reason and "Try Again" show in place of the page.
- After a restart the tab loads its last address again. Sign-ins stay, in AgentPier's own storage, separate from Safari.

## Side chat

- The content is the approved [04a Side Questions](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=45-1749), without the title line, because the tab now has the name.
- Return sends the question. The main chat's agent works on, and its own "Working" stays visible.
- A chat can have several side chats. They are gone after a restart, so no questions are stored.
- Side chats use the account of the chat. They have no choice of model or account.

## Closing

- Closing a tab without a running command asks nothing.
- IF a command runs, THEN a dialog names it. Cancel is the default, so Return never ends a command.
- Closing a chat with several running commands asks once.
- Closing the window or quitting asks nothing because of a terminal command.

## State patterns

All states are drawn in [12 Side Panel States](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=63-3765) or in the frame of their surface.

| Place | State | Text |
|---|---|---|
| Panel | No tabs | Open beside this chat |
| Terminal | Folder missing | **Folder not found** No terminal can start, because {folder} no longer exists. Button "Try Again" |
| Changes | No edits | **No edits yet** Files that {agent} edits in this chat appear here. |
| Changes | Cannot be read | **Cannot read the edits** The earlier messages of this chat could not be read. Button "Try Again" |
| Changes | Edit without a diff | The path alone |
| Browser | New tab | Enter an address |
| Browser | Loading | Loading |
| Browser | Server does not answer | **Cannot open this page** {host} did not answer. Check that the server is running. Button "Try Again" |
| Browser | Address does not exist | **Cannot open this page** {host} was not found. Check the address. Button "Try Again" |
| Browser | Offline | **Cannot open this page** This Mac is not connected to the internet. Button "Try Again" |
| Browser | Certificate not trusted | **Cannot open this page** The certificate of {host} is not trusted. Button "Try Again" |
| Side chat | Before the first question | **Ask about this chat** {agent} answers with this conversation in mind and keeps working in the chat. |
| Side chat | Message box | Ask a side question |
| Side chat | Below the message box | Answers only. Not added to the chat. |
| Side chat | Waiting | Working |
| Side chat | No answer, also offline or signed out | No answer: {reason} Button "Ask Again" |
| Close a tab | Command runs | **Close this terminal?** {program} is still running and will stop. Buttons: Cancel, Close Terminal |
| Close a chat | One command runs | **Close this chat?** {program} is still running and will stop. Buttons: Cancel, Close Chat |
| Close a chat | Several commands run | **Close this chat?** {number} terminal commands are still running and will stop. Buttons: Cancel, Close Chat |
| Remove a project | Commands run | The question of today, with the line on running commands |

## Keyboard and accessibility

| Key | What it does |
|---|---|
| ⌘T | Opens a terminal beside the chat, and shows the panel |
| ⌘W | Closes the side panel tab if the cursor is in the panel, otherwise the chat |
| ⌘J | Shows or hides the panel |
| ← and → | Move between tabs while the tab row has the focus |
| Esc | Closes the "+" menu |

- The focused tab has a ring in the focus colour.
- VoiceOver reads a tab as its type, name and whether it is selected, for example "Terminal, npm, selected". The close button reads "Close npm".
- The fade is only decoration. "+" and the hide button have names for VoiceOver.
- At 200% zoom and the smallest panel width, "+", the hide button and at least part of the selected tab stay visible.
- A dimmed Side Chat stays readable by VoiceOver, with its reason.

## Key flows

**Work beside a chat** (E07-UJ-1)

1. Mansour opens the panel of a chat without side panel tabs and chooses Terminal. They start the dev server; the tab is now called `npm`.
2. They press ⌘T. A second terminal opens to the right.
3. They choose Browser in the "+" menu and enter `localhost:3000/orders`. The page shows beside the chat.
4. The server stops. On reload, the reason shows and the address stays. They restart the server and click Try Again.

**Two chats** (E07-UJ-2)

1. Mansour selects another chat. The whole row changes to that chat's tabs, and the cursor stays out of the terminals.
2. They return. The row is as they left it, and `npm` still runs.

**Ask on the side** (E07-UJ-3)

1. While Codex works, Mansour opens a side chat and asks why it chose cookies.
2. The answer appears in the panel. The chat shows nothing new.

**Check the edits** (E07-UJ-4)

1. Mansour opens a changes tab and goes through the files.
2. The agent edits one more file. It joins the list without moving what they are reading.
