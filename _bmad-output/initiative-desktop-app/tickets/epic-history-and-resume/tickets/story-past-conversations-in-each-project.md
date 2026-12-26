---
id: 1
type: story
title: "Past conversations in each project"
parent: epic-history-and-resume
covers: ["E03-REQ-01", "E03-REQ-02", "E03-REQ-03", "E03-REQ-04", "E03-REQ-05", "E03-REQ-06", "E03-REQ-07", "E03-REQ-08", "E03-REQ-09", "E03-REQ-10", "E03-REQ-11", "E03-REQ-12", "E03-REQ-13"]
okrs: ["OKR-1", "OKR-2"]
invariants: ["INV-1", "INV-2", "INV-3", "INV-4", "INV-5", "INV-6", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-history-and-resume/epic-history-and-resume.md"]
after: ["1.3", "2.1"]
refined: true
hitl: false
risk: medium
---

# Past conversations in each project

## Description

Mansour sees the latest conversations of a project below it in the sidebar, and on a new tab. One click opens a conversation as a tab, and it continues there.

- **Which ones:** Claude and Codex conversations of every configured account, wherever they began: in a terminal, in the official apps or in AgentPier.
- **Where:** three rows under "Earlier" in the sidebar, and the same three under "Continue in" on a new tab. Conversations that are open in a tab are left out.
- **Which project:** the one whose folder the conversation began in. One from a subfolder or a worktree shows when that folder is a project too.
- **Opening one** brings back its account, folder and messages. Nothing is sent until Mansour sends a message.
- **Closing a tab is harmless:** its conversation is at the top of the list.
- **An account that cannot be read** is named, and the others still show.

"Show all" opens the search from "Find anything with ⌘K". Until that is built, the link is left out.

## Requirements

- **E03-REQ-01 — Earlier list:** WHEN Mansour selects a project, the sidebar shall list its three latest past conversations under "Earlier".
- **E03-REQ-02 — What a row shows:** Each past conversation shall show its account mark, title and age.
- **E03-REQ-03 — All accounts:** AgentPier shall include the conversations of every configured Claude and Codex account.
- **E03-REQ-04 (OKR-1) — Started anywhere:** AgentPier shall include conversations that began in a terminal, an official app or AgentPier.
- **E03-REQ-05 — Project folder:** AgentPier shall list a conversation only under the project whose folder it ran in.
- **E03-REQ-06 — Left out:** AgentPier shall leave out subagent, archived and empty conversations.
- **E03-REQ-07 (OKR-2) — Closed tabs:** WHEN Mansour closes a tab with a conversation, AgentPier shall list that conversation as a past one.
- **E03-REQ-08 — New tab page:** A tab without a started agent shall list the three latest past conversations under "Continue in" and the project name.
- **E03-REQ-09 — Reopen:** WHEN Mansour opens a past conversation, AgentPier shall open it as a tab with its own account and folder.
- **E03-REQ-10 — Already open:** IF the conversation is open in a tab, THEN AgentPier shall select that tab.
- **E03-REQ-11 — Up to date:** WHEN AgentPier becomes the active app, AgentPier shall update the list of the selected project.
- **E03-REQ-12 — One account fails:** IF the conversations of an account cannot be read, THEN AgentPier shall name that account and show the others.
- **E03-REQ-13 — Titles are not saved:** AgentPier shall not write conversation titles to disk.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-4` (Close is safe), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: any conversation, name or archive mark. AgentPier only reads them.
- Must not change: ⇧⌘T, and the tabs that come back after a restart.
- Out: search, and renaming, archiving or deleting conversations.
- Out: Copilot conversations; owner: epic-copilot-accounts.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E03-REQ-01 | Select a project with more than three past conversations | "Earlier" under the project lists the three with the latest messages, newest first | By hand in the app |
| E03-REQ-01, few or none | Select a project with two past conversations, then one with none | Two rows; then no "Earlier" heading at all | By hand in the app |
| E03-REQ-01, other project | Select another project | Its own list opens, and the first project shows none | By hand in the app |
| E03-REQ-01, slow list | Select a project right after the app starts, then type in a chat and switch tabs at once | Typing and switching never wait for the list; the rows appear when they are ready | By hand in the app |
| E03-REQ-01, quick change | Switch between three projects several times in quick succession | The list always belongs to the selected project | By hand in the app |
| E03-REQ-02 | Compare the rows with the frame "01 Main Workspace" | Each row shows the account's logo, one line of title and the age; a long title is shortened, the age is not | By hand in the app |
| E03-REQ-02, title | Conversations with a name given by Mansour, with one from the agent, and with none | The given name, the agent's name, and the first message on one line | Self-check |
| E03-REQ-02, age | Last messages 0 and 5 minutes, 2 hours, 1 day, 3 days, 3 weeks and 2 years ago | "Now", "5m", "2h", "Yesterday", the weekday, the day and month, and the same with the year | Self-check |
| E03-REQ-02, time of last message | An old conversation whose file was changed today without a new message | It keeps its old age and place | Self-check |
| E03-REQ-03 | In one folder, start a conversation with each configured account in turn, and look at the list after each one | The new conversation is at the top every time, with the logo of its account | By hand in the app |
| E03-REQ-03, removed account | Take an account out of the accounts file and reopen | Its conversations are no longer listed, and there is no error | Self-check |
| E03-REQ-04, terminal | In a project folder, start one conversation with `claude` and one with `codex` and tell each a word. Open both in AgentPier and ask for the word | Both are listed, show their earlier messages and answer with the word | By hand in the app |
| E03-REQ-04, official apps | Look for a conversation from the Claude app and one from the Codex app or its editor extension | Both are listed and continue | By hand in the app |
| E03-REQ-04, AgentPier | Start a Codex chat in AgentPier with the version before "Codex answers live" and one with the new version | Both are listed after their tabs are closed | By hand in the app |
| E03-REQ-05 | Have conversations in a project folder, in a subfolder and in a worktree of it | The project lists only the first. The others show when their folder is added as a project | Self-check, and by hand |
| E03-REQ-05, folder changed on the way | A conversation that began in the project folder and later worked in a subfolder | It is listed under the project it began in, and only there | Self-check |
| E03-REQ-05, similar names | Two projects whose paths differ only by a dash and a slash, such as `a-b` and `a/b` | Each lists only its own conversations | Self-check |
| E03-REQ-05, two spellings | A folder reached through a link, and one typed in other upper and lower case | The conversations are found in both cases | Self-check |
| E03-REQ-06, subagents | A conversation in which Claude, and one in which Codex, used subagents | One row for each conversation, none for a subagent | Self-check, and by hand |
| E03-REQ-06, archived | Archive one conversation in the Claude app and one in Codex, then return to AgentPier | Both are gone from the list. Taken out of the archive, they are back | By hand in the app |
| E03-REQ-06, empty | Conversations without a message from Mansour, or without any answer | Not listed | Self-check |
| E03-REQ-07 | Close a Claude and a Codex tab after an answer | Each appears at the top of "Earlier" without another click | By hand in the app |
| E03-REQ-07, while working | Close a tab while its agent works, and confirm | The agent stops, the conversation is listed, and it can be continued | By hand in the app |
| E03-REQ-07, after a restart | Close a tab, quit, reopen, and open the conversation from the list | It opens with its messages and continues | By hand in the app |
| E03-REQ-07, open tabs | Look at "Earlier" while conversations of the project are open in tabs | Open conversations are not listed there | By hand in the app |
| E03-REQ-08 | Press ⌘N in a project with past conversations | Below the message box: "Continue in" with the project name, and the same three rows as in the sidebar | By hand in the app |
| E03-REQ-08, first message | Send the first message | "Continue in" is gone from this tab | By hand in the app |
| E03-REQ-08, none | Press ⌘N in a project without past conversations | No heading and no empty space for it | By hand in the app |
| E03-REQ-09 | Click a past conversation of the second Claude account while a Codex tab is in front | A new tab opens with that account, the project folder and the earlier messages | By hand in the app |
| E03-REQ-09, empty tab in front | Press ⌘N, type nothing, and choose a row under "Continue in" | The conversation takes this tab; no empty tab is left | By hand in the app |
| E03-REQ-09, text in front | Do the same after typing a few words | A new tab opens; the first tab keeps the words | By hand in the app |
| E03-REQ-09, model and effort | Open a conversation that ran with another model and effort, and one whose agent reports none | The first shows its own model and effort, the second the default. A message uses what is shown | By hand in the app |
| E03-REQ-09, gone | Open a conversation that was deleted after the list was read | The tab says that it cannot be continued and offers a new chat; the row disappears | By hand in the app |
| E03-REQ-09, folder missing | Select a project whose folder was moved, and open a past conversation | Messages show, and sending is refused with the missing folder as reason | By hand in the app |
| E03-REQ-10 | Open a past conversation, then click its row again very quickly | One tab only | By hand in the app |
| E03-REQ-10, restored tab | Close a tab, bring it back with ⇧⌘T, and choose its conversation in a list that was read before | The existing tab comes to the front, with its unsent text | Self-check, and by hand |
| E03-REQ-11 | Continue a conversation in a terminal, start another one there, then return to AgentPier | Both are at the top, with the new age, without a click | By hand in the app |
| E03-REQ-11, calm | Switch between AgentPier and another app ten times quickly | The list does not flicker or lose its place, and no `codex` process stays behind | By hand in the app |
| E03-REQ-12, Codex | Run the test build with a Codex account whose program cannot start | A notice names this account and the reason; the Claude rows are there | Self-check, and by hand |
| E03-REQ-12, Claude | The same with an account whose conversation folder cannot be read | The notice names this account; the others show | Self-check |
| E03-REQ-12, no answer | A Codex account that never answers | After 20 seconds the notice names it; the app stays usable all the time | Self-check |
| E03-REQ-12, damaged file | One conversation file with broken lines, one cut off in the middle, one with unknown entries | Readable ones are listed, others left out, and the account counts as readable | Self-check |
| E03-REQ-12, new account | An account that has never been used and has no conversation folder | No row and no notice | Self-check |
| E03-REQ-13 | Name a conversation with a made-up word, list it, open it, close it and quit. Search `~/.config/session-composer`, `~/.cache/agentpier` and AgentPier's own preferences for the word | No match | By hand |
| Many conversations | Select the project with the most conversations on this Mac | The rows show within 2 seconds, and typing stays smooth | By hand in the app |
| Keyboard and VoiceOver | Reach a row under "Earlier" and one under "Continue in" with the keyboard, then with VoiceOver | Return opens it. VoiceOver reads account, title and age | By hand in the app |
| INV-1 | Search the same three places for a word from a message of a listed conversation | No match | By hand |
| INV-2 | Watch which files the test build opens while it lists all accounts | No sign-in file, Keychain item or `.claude.json` is read by AgentPier itself | By hand |
| INV-3 | Compare the settings files of all accounts, and the archive marks of the Claude app, before and after listing and opening | Unchanged | By hand |
| INV-4 | Open a past conversation, send a message, force AgentPier to quit while the agent works, and reopen | The tab is back and offers to continue | By hand in the app |
| INV-6 | Open a conversation of the second Codex account and ask for `$CODEX_HOME` and the folder | Both belong to the account and project the tab shows | By hand in the app |
| INV-7 | Open five past conversations and wait one minute without a message | No agent works, no message is sent, and the conversations' ages do not change | By hand in the app |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent codex` | The installer finishes. The launcher opens with Codex chosen and can start a session | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added. It uses made-up conversations.

Verify: Start a Claude and a Codex conversation in a terminal in a project folder, find both under that project in AgentPier, open them, and ask each for a word given before.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-history-and-resume/epic-history-and-resume.md, section Requirements
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-986 (01 Main Workspace, "Earlier" in the sidebar)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-1478 (03 New Session, "Continue in")
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=25-1724 (03a New Session / Claude, the newer look of a new tab)

## Notes

- Decision: 2026-12-26 — "Continue in" stays on a new tab, below the message box. The older frame 03 draws it; the newer frames 03a to 03c do not.
- Decision: 2026-12-26 — A conversation belongs to the folder it began in, also if the agent changed folder later.
- Decision: 2026-12-26 — A conversation that is archived in the Claude app is left out. The mark is only in that app's own files, which AgentPier reads and never changes. If they cannot be read, the conversation is listed.
- Checked on this Mac, 2026-12-26: in 55 of 160 recent Claude conversations the agent changed folder on the way. In 401 of 410 the first folder matches the one Claude stores the conversation under.
- Checked: 207 of 1,860 conversations in the Claude app are archived. About 9% of the Claude conversations have no title, so the first message is used.
- Checked: Codex can filter by folder. Its full list for one folder took 1.5 to 6.5 s; the list from its own index (`useStateDbOnly`) came at once with the same number of conversations.
- For the builder: show the index list first and let the full one correct it. Codex must be asked for all kinds (`cli`, `vscode`, `exec`, `appServer`).
- For the builder: Claude's folder names replace slashes and dashes alike, so the folder has to be read from the conversation itself.
- Known limit: AgentPier cannot tell reliably that a conversation is open in another app.
