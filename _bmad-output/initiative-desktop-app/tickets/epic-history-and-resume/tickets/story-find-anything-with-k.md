---
id: 2
type: story
title: "Find anything with ⌘K"
parent: epic-history-and-resume
covers: ["E03-REQ-14", "E03-REQ-15", "E03-REQ-16", "E03-REQ-17", "E03-REQ-18", "E03-REQ-19", "E03-REQ-20", "E03-REQ-21"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-5", "INV-6", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-history-and-resume/epic-history-and-resume.md"]
after: [1]
refined: true
hitl: false
risk: low
---

# Find anything with ⌘K

## Description

Mansour presses ⌘K, types part of a name and goes there. One search covers all projects in the sidebar.

- **What it finds:** open tabs, past conversations, projects and four actions: New session, New terminal, Reopen closed tab, Add project.
- **How it matches:** a name is found if it contains the text, in upper or lower case. Message texts are not searched.
- **Return** opens the chosen row. ⌘↩ opens a past conversation in a new tab, and Esc closes the search without a change.
- **"Show all"** under a project opens the same search with only that project's past conversations.

## Requirements

- **E03-REQ-14 — Open search:** WHEN Mansour presses ⌘K or clicks Search, AgentPier shall open the search palette.
- **E03-REQ-15 — Groups:** The search palette shall group its results into open tabs, past conversations, projects and actions.
- **E03-REQ-16 — Match:** WHEN Mansour types in the palette, AgentPier shall show the entries whose name contains the text.
- **E03-REQ-17 — All projects:** The search palette shall search the past conversations of every project in the sidebar.
- **E03-REQ-18 — Open a result:** WHEN Mansour presses Return on a result, AgentPier shall open it.
- **E03-REQ-19 — Open in a new tab:** WHEN Mansour presses ⌘Return on a past conversation, AgentPier shall open it in a new tab.
- **E03-REQ-20 — Show all:** WHEN Mansour clicks "Show all", AgentPier shall open the palette with all past conversations of that project.
- **E03-REQ-21 — Close search:** WHEN Mansour presses Esc in the palette, AgentPier shall close it without a change.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: how a past conversation opens, from "Past conversations in each project".
- Must not change: existing shortcuts, and the launcher window. It has no palette.
- Out: search inside messages, and Copilot conversations; owner of these: epic-copilot-accounts.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E03-REQ-14 | Press ⌘K, close, then click Search in the sidebar | The palette opens both times, over the dimmed window, with the cursor in its field | By hand in the app |
| E03-REQ-14, from everywhere | Press ⌘K with the cursor in a draft, in a terminal and in the side panel's terminal | It opens; nothing is typed into the draft or the shell, and the terminal is not cleared | By hand in the app |
| E03-REQ-14, already open | Press ⌘K while the palette is open | It closes, like Esc | By hand in the app |
| E03-REQ-14, no project | Press ⌘K in an AgentPier without projects | It opens and offers only actions that work then, such as "Add project" | By hand in the app |
| E03-REQ-14, menu open | Press ⌘K while the account or model menu is open | The menu closes and the palette opens | By hand in the app |
| E03-REQ-15 | Type a word that is in the name of a tab, of a past conversation and of a project | Four groups in this order: Open tabs, Past conversations, Projects, Actions, as in the frame | By hand in the app |
| E03-REQ-15, empty group | Type a word that only a project has | "Projects" and "Actions" show; the other headings do not | Self-check |
| E03-REQ-15, once only | Search for a conversation that is open in a tab | It shows under "Open tabs" and not under "Past conversations" | Self-check |
| E03-REQ-15, rows | Compare the rows with the frame "05 Search Palette" | Tabs show logo, project and state; conversations logo, project and age; projects their path; actions their shortcut | By hand in the app |
| E03-REQ-15, nothing typed | Open the palette and type nothing | All open tabs, the latest past conversations, all projects and the four actions; the first row is chosen | By hand in the app |
| E03-REQ-16 | Type "rate", then "RATE" | The same results: every name that contains it, also in the middle of a word, with the match in bold | Self-check, and by hand |
| E03-REQ-16, accents and spaces | Search "uber" for "Übersicht", and a word with spaces before and after | Both are found | Self-check |
| E03-REQ-16, special characters | Type a star, a bracket, a backslash and an emoji | They are taken as they are, without an error | Self-check |
| E03-REQ-16, order | A word with many matches in past conversations | Newest first, and all of them can be reached by scrolling | Self-check |
| E03-REQ-16, no match | Type a word that nothing contains | "No results", and the four actions stay | By hand in the app |
| E03-REQ-16, message text | Type a word that is only inside a message | It is not found; only names are searched | Self-check |
| E03-REQ-16, quick typing | Type a long word quickly, delete it and type another | The results always fit the text in the field, and typing never waits | By hand in the app |
| E03-REQ-17 | Search for an old conversation of a project that is not selected | It is found, with the name of its project | By hand in the app |
| E03-REQ-17, all accounts | Search for one conversation of each account | All are found, however old | By hand in the app |
| E03-REQ-17, folder not added | Search for a conversation in a folder that is not a project | Not found | Self-check |
| E03-REQ-17, still reading | Press ⌘K right after the app starts and type at once | Tabs, projects and actions show immediately, with a sign that conversations are still being read; the chosen row does not jump when they arrive | By hand in the app |
| E03-REQ-17, account fails | Search while one account cannot be read | The palette names this account and shows the results of the others | Self-check, and by hand |
| E03-REQ-18, tab | Choose an open tab of another project and press Return | That project and tab come to the front | By hand in the app |
| E03-REQ-18, conversation | Choose a past conversation of another project and press Return | Its project is selected, and it opens with its account, folder and messages | By hand in the app |
| E03-REQ-18, where it opens | Press Return with an empty new tab in front, then with a new tab that holds text | The first is used; the second keeps its text and a new tab opens | By hand in the app |
| E03-REQ-18, project | Choose a project and press Return | The project is selected with the tab that was last in front | By hand in the app |
| E03-REQ-18, actions | Choose each of the four actions and press Return | The same as ⌘N, ⌘T, ⇧⌘T and ⌘O. "Reopen closed tab" is not offered if there is none | By hand in the app |
| E03-REQ-18, keys and mouse | Go through all groups with ↓ and ↑, then click a row | The chosen row is always visible, headings are skipped, and a click opens the row | By hand in the app |
| E03-REQ-18, nothing chosen | Press Return when there is no result | Nothing opens and no message is sent | By hand in the app |
| E03-REQ-18, input method | Write an accented letter with ⌥E in the field and confirm it with Return | The letter is typed; no result opens | By hand in the app |
| E03-REQ-18, gone meanwhile | Press Return on a conversation that was deleted a moment ago | A tab says that it cannot be continued and offers a new chat | By hand in the app |
| E03-REQ-19 | Press ⌘↩ on a past conversation with an empty new tab in front | It opens in a further tab, and the empty tab stays | By hand in the app |
| E03-REQ-19, other rows | Press ⌘↩ on a tab, a project and an action | The same as Return | By hand in the app |
| E03-REQ-20 | Click "Show all" under "Earlier" | The palette opens with only this project's past conversations, newest first, and shows the project's name | By hand in the app |
| E03-REQ-20, search in it | Type a word there, then delete it | Only this project is searched; then all its conversations are back | By hand in the app |
| E03-REQ-20, left again | Close it and press ⌘K | The palette searches everything again | By hand in the app |
| E03-REQ-20, link | Look at projects with three and with four past conversations | "Show all" shows only when there are more than three | By hand in the app |
| E03-REQ-21 | Type two lines in a draft, select a word, press ⌘K, type and press Esc | The palette is gone; draft, selection and cursor are as before, and the next letter replaces the word | By hand in the app |
| E03-REQ-21, new tab | Press ⌘K and Esc on a new tab without text | Only the palette closes, not the tab | By hand in the app |
| E03-REQ-21, working agent | Press ⌘K and Esc while an agent works or waits for approval | The agent is not stopped and the request is not refused | By hand in the app |
| E03-REQ-21, click outside | Click next to the palette | It closes, and the click does nothing else | By hand in the app |
| E03-REQ-21, opened again | Close the palette with text in it and open it again | The field is empty | By hand in the app |
| Many conversations | Search across all projects on this Mac | Results follow each letter without a visible wait | By hand in the app |
| Small window | Open the palette in the narrowest and lowest window | The field and the hints stay visible, and the results scroll | By hand in the app |
| VoiceOver | Search and move through the results with VoiceOver | It reads the group, name, project and state or age, and the number of results | By hand in the app |
| INV-1 | Search for a made-up word, open a result and quit. Search `~/.config/session-composer`, `~/.cache/agentpier` and AgentPier's own preferences for it | No match | By hand |
| INV-6 | Open a conversation of the second Codex account from the palette and ask for `$CODEX_HOME` and the folder | Both belong to the account and project the tab shows | By hand in the app |
| INV-7 | Open three past conversations from the palette and wait one minute | No agent works and no message is sent | By hand in the app |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent codex` | The installer finishes. The launcher opens with Codex chosen; ⌘F still opens its project list | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added. It uses made-up conversations.

Verify: Press ⌘K, type a word from the title of an old conversation in another project, press Return, and continue it.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-history-and-resume/epic-history-and-resume.md, section Requirements
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-2062 (05 Search Palette)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-986 (01 Main Workspace, Search and "Show all" in the sidebar)

## Notes

- Decision: 2026-12-26 — The four actions always show, whatever is typed, as Figma draws them for the text "rate".
- Decision: 2026-12-26 — The Search field stays in the sidebar, directly below "New chat". Frames 01 and 05 draw the field, the newer frames 03a to 03c only "New chat".
- Decision: 2026-12-26 — Without text the palette shows open tabs, the ten latest past conversations, projects and actions. Figma draws no such state.
- Checked in the code: ⌘K is free in the workspace and in the launcher.
- Checked: reading the titles of about 1,850 Claude conversations took 1.5 s, so the palette searches a list in memory and does not read files for each letter.
- For the builder: Esc closes an empty new tab today, and refuses a request in the approved design. An open palette must take the key first.
- PastConversations.conversations(in:except:) holds all past conversations of a project; WorkspaceController.open(_:in:) opens one as a tab.
