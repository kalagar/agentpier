---
id: 3
type: story
title: "Past Copilot conversations"
parent: epic-copilot-accounts
covers: ["E06-REQ-17", "E06-REQ-18", "E06-REQ-19"]
okrs: []
invariants: ["INV-1", "INV-2", "INV-6", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-copilot-accounts/epic-copilot-accounts.md"]
after: [2, "3.2"]
refined: true
hitl: false
risk: medium
---

# Past Copilot conversations

## Description

Earlier Copilot conversations are found and continued like those of Claude and Codex: under their project, on a new tab, and with ⌘K.

- **Which ones:** conversations of the Copilot account on this Mac, also those that began in a terminal.
- **Opening one** brings back its folder and messages under the Copilot account. Nothing is sent until Mansour sends a message.
- **If Copilot cannot be asked,** Copilot is named, and Claude and Codex conversations show without waiting.

## Requirements

- **E06-REQ-17 — History:** AgentPier shall list past Copilot conversations under their project.
- **E06-REQ-18 — Reopen:** WHEN Mansour opens a past Copilot conversation, AgentPier shall open it as a tab.
- **E06-REQ-19 — Search:** The search palette shall find Copilot conversations by title.

Detail of these three:

- IF Copilot cannot be asked for its conversations, THEN AgentPier shall name Copilot and the reason.
- WHILE Copilot's list is being read, AgentPier shall show the Claude and Codex conversations.
- AgentPier shall leave out empty, subagent and cloud Copilot conversations.
- WHEN Mansour opens a past Copilot conversation, AgentPier shall send no message until Mansour sends one.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-2` (Hands off logins), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: the rules from "Past conversations in each project" and "Find anything with ⌘K". They apply to Copilot too, except the notice on a Mac where Copilot was never used (Decision 2026-12-29).
- Out: conversations that run on GitHub's servers, and renaming or deleting.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E06-REQ-17 | Select a project in which Copilot was used in a terminal | Its conversations are under "Earlier" and "Continue in" among those of Claude and Codex, by time, with the Copilot logo, title and age | By hand in the app |
| E06-REQ-17, folder | Conversations in the project, in a subfolder and in a worktree | Only those that began in the project folder | Self-check |
| E06-REQ-17, title | A conversation renamed in Copilot, and one with only Copilot's own title | The given name, then Copilot's title, each on one line | By hand in the app |
| E06-REQ-17, left out | An empty conversation, one of a subagent, and one that runs on GitHub's servers | None of them is listed | By hand in the app |
| E06-REQ-17, several pages | More conversations than Copilot sends at once | None is missing, and none shows twice | Self-check |
| E06-REQ-17, closed tab | Close a Copilot tab after an answer | Its conversation is at the top of the list | By hand in the app |
| E06-REQ-17, cannot be read | Copilot is not installed, refuses the request, or does not answer within 20 seconds | The notice names Copilot and the reason. Claude and Codex conversations show at once, without waiting for it | Self-check, and by hand |
| E06-REQ-17, never installed | Select a project on a Mac where Copilot is not installed and was never used | The notice names Copilot and says that it is not installed | Self-check |
| E06-REQ-17, never used | Copilot is installed, signed in and has no conversation | No row and no notice | Self-check |
| E06-REQ-18 | Open last week's conversation from the terminal and ask for a word given before | It opens as a tab with its folder and messages under Copilot, and Copilot knows the word | By hand in the app |
| E06-REQ-18, already open | Open a conversation that is open in a tab | That tab comes to the front | By hand in the app |
| E06-REQ-18, model and effort | Open a conversation that ran with another model | The tab shows its model and effort if Copilot reports them, and otherwise the default | By hand in the app |
| E06-REQ-18, long one | Open a very long conversation | The latest part shows with a note, and the app stays usable meanwhile | By hand in the app |
| E06-REQ-18, gone | Open one that was deleted in Copilot | The tab says that it cannot be continued and offers a new chat | By hand in the app |
| E06-REQ-18, used elsewhere | Open one that is in use in a terminal and send a message | If Copilot refuses, its reason shows and the message stays; otherwise the conversation continues | By hand in the app |
| E06-REQ-19 | Press ⌘K, type a word of a Copilot title from another project, and press Return | It is found with logo, project and age, and opens | By hand in the app |
| E06-REQ-19, Show all | Click "Show all" in a project with Copilot conversations | They are among the others, by time | By hand in the app |
| E06-REQ-19, open tab | Search for a Copilot conversation that is open in a tab | It shows once, under "Open tabs" | Self-check |
| E06-REQ-19, speed | Search while the Copilot list is still being read | Results of the others show, with a sign that reading goes on | By hand in the app |
| E06-REQ-19, cannot be read | Search while Copilot cannot be asked | The search names Copilot and the reason, and shows the other results | Self-check |
| Claude and Codex | Compare their lists and search results before and after this change | The same | By hand in the app |
| INV-1 | Search `~/.config/session-composer`, `~/.cache/agentpier` and AgentPier's own preferences for a made-up title | No match | By hand |
| INV-2 | Watch which files AgentPier opens while it lists | No sign-in file and no Keychain item | By hand |
| INV-6 | Open a past Copilot conversation, ask it to run `pwd`, and check the launch for token variables | The folder is the tab's, and no token variable reaches Copilot, so it uses its saved sign-in | By hand, and self-check |
| INV-7 | Open three past Copilot conversations and wait one minute | No message is sent, and their ages do not change | By hand in the app |
| Installer and launcher | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent codex` | The installer finishes. The launcher opens with Codex chosen and shows no Copilot | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added. They use messages in the shape Copilot sends, with made-up text.

Verify: Find last week's Copilot conversation with search, open it, and continue it.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-copilot-accounts/epic-copilot-accounts.md, section Requirements
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-986 (01 Main Workspace, "Earlier" in the sidebar)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-2062 (05 Search Palette)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-1478 (03 New Session, "Continue in")
- related — _bmad-output/initiative-desktop-app/tickets/epic-history-and-resume/tickets/story-find-anything-with-k.md
- related — _bmad-output/initiative-desktop-app/tickets/epic-history-and-resume/tickets/story-past-conversations-in-each-project.md

## Notes

- Decision: 2026-12-29 — One Copilot account (epic). The two-account cases are removed.
- Decision: 2026-12-29 — Conversations that run on GitHub's servers are left out, as the cloud conversations of Claude and Codex are. Confirmed by Mansour.
- Checked 2026-12-29, Copilot CLI 1.0.129: the connection lists conversations with id, folder, title and time of the last change. It gave 19, all with a title, in one page. It gives no model, effort or kind of conversation.
- Not checked, check first: whether the list holds empty, subagent or cloud conversations, and how to tell them apart.
- Not checked: whether opening a conversation without sending a message changes its time (INV-7), and whether a rename changes the title.
- Decision: 2026-12-29 — A Mac without Copilot shows the notice, also if Copilot was never used there. Stated by Mansour.
- Known, not tried: the files in `session-state` have no documented format, so AgentPier asks Copilot and does not read them.
