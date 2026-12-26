---
id: 5
type: story
title: "New chat matches the approved layout"
parent: epic-projects-and-tabs
covers: ["E01-REQ-33", "E01-REQ-34"]
okrs: ["OKR-1"]
invariants: ["INV-5", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/epic-projects-and-tabs.md"]
after: [4]
refined: true
hitl: true
risk: medium
---

# New chat matches the approved layout

## Description

A new chat looks like the approved Figma frames: a sidebar with "New chat" and "Settings", tabs across the full width, and the message box in the centre. All controls stay reachable in a narrow window.

**As in the frames**
- **Sidebar:** "New chat" with its shortcut at the top, "Settings" at the bottom.
- **Tabs:** they share the width equally. The selected one is tinted and underlined.
- **Centre:** logo, "What are we building today?", and a message box with account, model and effort on the left, microphone and send on the right.
- **Bottom:** the key hints.

**Different from the frames**
- **Projects stay in the sidebar.** The frames draw past chats by day instead. Past chats follow in "Past conversations in each project".
- **Tabs keep more than a provider name:** the title of a started chat, its state, the close button, the "+" menu and terminal tabs.
- **The account name shows** where the frames say "Claude" or "Codex", because there are two accounts of each.
- **The terminal panel button and the notes below the message box** stay.
- **Zoom** control and hints follow in "Zoom the whole app with the keyboard".
- **Provider colours**, the glow and the Copilot tab follow in "Each tab follows its provider". Until then the colours of today stay.

## Requirements

- **E01-REQ-33 — New Session:** WHEN a new chat opens, AgentPier shall show the shared sidebar, tab strip and centered composer from the approved frames.
- **E01-REQ-34 — Working controls:** AgentPier shall keep project, account, model, effort, voice, send and keyboard actions reachable as the window narrows.

## Invariants & Boundaries

- Binding invariants: `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder)
- Must not change: what a shortcut does, and how a chat starts.
- Must not change: the launcher window keeps its folder choice, dropping a folder on it, and recent projects.
- Must not change: a running chat, apart from the sidebar and tabs around it.
- No control or hint shows before it works.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E01-REQ-33 | Open a new chat with a Claude account in a window of 1280 × 1024 and compare it with the Claude frame | Sidebar, tabs, heading, message box and its controls have the place, size and text of the frame, apart from the differences listed above | By hand in the app |
| E01-REQ-33 | The same with a Codex account and the Codex frame | The layout is the same as in the Claude tab | By hand in the app |
| E01-REQ-33, sidebar | Look at the sidebar with two projects | "New chat" with "⌘ N" is at the top, the projects are below it, and "Settings" is at the bottom | By hand in the app |
| E01-REQ-33, many projects | Add more projects than fit in the window | The project list scrolls; "New chat" and "Settings" stay visible | By hand in the app |
| E01-REQ-33, New chat | Click "New chat", then press ⌘N | Each opens one new tab in the selected project, with the cursor in the message box | By hand in the app |
| E01-REQ-33, no project | Remove all projects | "New chat" is disabled, and the window offers to add a project | By hand in the app |
| E01-REQ-33, Settings | Click "Settings", then press ⌘, | The same settings window opens both times | By hand in the app |
| E01-REQ-33, tabs | Open one, two and three tabs | The tabs share the full width equally; the selected one is tinted and underlined, as in the frame | By hand in the app |
| E01-REQ-33, tab names | Send a first message in a new chat | The tab shows the account name before, and the title of the chat after | By hand in the app |
| E01-REQ-33, tab state | Let one agent work, one ask for permission and one finish, each in a tab that is not selected | Each tab shows "Working", "Needs you" or "Finished", as before this change | By hand in the app |
| E01-REQ-33, many tabs | Open twelve tabs | Tabs do not get narrower than a readable title; the row scrolls, and the selected tab is visible | By hand in the app |
| E01-REQ-33, tab actions | Open a terminal tab and close a tab, each with the mouse | Both work without a menu or a shortcut that was not needed before | By hand in the app |
| E01-REQ-33, long text | Paste 40 lines into the message box | The box grows to its limit and then scrolls; its controls stay visible | By hand in the app |
| E01-REQ-33, notes | Select a Codex account, then an account that is not signed in | The permission note, then the reason why the chat cannot start, shows below the message box | By hand in the app |
| E01-REQ-33, key hints | Read the hints at the bottom and use each one | Start and Close work; no hint names a shortcut that does nothing | By hand in the app |
| E01-REQ-34 | Make the window as narrow as it goes, with the longest account and model names | Account, model, effort, microphone and send are complete and can be clicked; controls move to a second line before anything is cut | By hand in the app |
| E01-REQ-34, sizes | Set the window to 1280, 900 and 640 points wide, at 600 points height | At each size the heading, message box and all its controls can be reached, also by scrolling | By hand in the app |
| E01-REQ-34, side panel | Open the terminal panel in a window 900 points wide | No control of the message box is covered or cut | By hand in the app |
| E01-REQ-34, hidden sidebar | Hide the sidebar, then use ⌘N and ⌘, | Both work, and the sidebar can be shown again with the mouse | By hand in the app |
| E01-REQ-34, menus | In the narrowest window open the account, model and effort menus | Each menu is completely inside the window or scrolls | By hand in the app |
| E01-REQ-34, keyboard | Without the mouse: ⌘N, type, choose an account with ⌘2, a model with ⇧⌘M and an effort with ⇧⌘E, then press ⌘↩ | The chat starts with these choices and the typed text | By hand in the app |
| E01-REQ-34, voice | Press the microphone, then ⇧⌘D | Dictation starts both times, and the text goes into the message box | By hand in the app |
| E01-REQ-34, Esc | Press Esc in an empty new chat, then in one with text | The empty one closes; the one with text stays | By hand in the app |
| E01-REQ-34, VoiceOver | Move through the sidebar, tabs and message box with VoiceOver | Every control has a name, and the selected tab is announced as selected | By hand in the app |
| Draft and focus | Type in a new chat, open another tab and another project, then come back | The text is unchanged, and the cursor is at its end | By hand in the app |
| After a restart | Quit with two projects and unsent text in three tabs, then reopen | Projects, tabs, order, selection and texts are back | By hand in the app |
| Suggested replies | Hold a few turns with Claude after starting from the new layout | A suggestion shows in the chat's message box, and Tab takes it, as before | By hand in the app |
| INV-6 | Select the second project, start a chat with the second Claude account, and ask for its folder | It runs in the second project's folder and under that account; the message box named that account before the start | By hand in the app |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent claude` | The installer finishes. The launcher window opens with the folder choice and recent projects, and a session starts from it | By hand |

Mansour does the comparison with the frames.

Verify: Compare a new chat at 1280 × 1024 with the frames. Open two projects, start a chat in the selected folder, change tabs, and check text, cursor and suggested replies. Then make the window narrow and look for cut controls.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/epic-projects-and-tabs.md, section Requirements
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=25-1724 (Claude New Session)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=25-1780 (Codex New Session)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=25-1836 (Copilot New Session)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-986 (01 Main Workspace: projects in the sidebar, tab states)

## Notes

- Decision: 2026-12-26 — Projects stay in the sidebar, and past chats are listed below their project as planned in epic-history-and-resume. The new frames show no projects, but the approved story keeps project navigation.
- Decision: 2026-12-26 — A started chat shows its title and state in its tab. The frames show only new chats, so provider names alone fit there.
- Decision: 2026-12-26 — The two accounts of a provider are told apart by name in the tab and in the message box (INV-6).
- Figma sizes at 1280 × 1024: sidebar 256 wide, tab row 46 high, message box 624 × 162, controls 34 high, send button 36.
- Checked in the code: the message box is shared with the launcher (`ComposerView`). The window has no smallest size today; the builder sets one that the narrow cases pass.
- Figma draws no narrow window, no tab state and no "+" in these frames. Ask Mansour before adding a new visual element for one.
