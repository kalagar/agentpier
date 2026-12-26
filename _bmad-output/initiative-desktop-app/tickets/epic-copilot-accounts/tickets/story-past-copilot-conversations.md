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
refined: false
hitl: false
risk: medium
---

# Past Copilot conversations

## Description

Earlier Copilot conversations are found and continued like those of Claude and Codex: under their project, on a new tab, and with ⌘K.

- **Which ones:** conversations on this Mac of every configured Copilot account, also those that began in a terminal.
- **Opening one** brings back its account, folder and messages. Nothing is sent until Mansour sends a message.
- **If Copilot cannot be asked,** its account is named, and the others show without waiting.

**Draft until the trial is done.** "Can two Copilot accounts run side by side?" shows whether Copilot tells folder, title and date of a conversation. The cases on these points may change then.

## Requirements

- **E06-REQ-17 — History:** AgentPier shall list past Copilot conversations under their project.
- **E06-REQ-18 — Reopen:** WHEN Mansour opens a past Copilot conversation, AgentPier shall open it as a tab.
- **E06-REQ-19 — Search:** The search palette shall find Copilot conversations by title.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-2` (Hands off logins), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: the rules from "Past conversations in each project" and "Find anything with ⌘K". They apply to Copilot too.
- Out: conversations that run on GitHub's servers, and renaming or deleting.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E06-REQ-17 | Select a project in which Copilot was used in a terminal | Its conversations are under "Earlier" and "Continue in" among those of Claude and Codex, by time, with the Copilot logo, title and age | By hand in the app |
| E06-REQ-17, both accounts | Hold a conversation with each account in one folder | Both are listed, each with the name of its account when it is opened | By hand in the app |
| E06-REQ-17, folder | Conversations in the project, in a subfolder and in a worktree | Only those that began in the project folder | Self-check |
| E06-REQ-17, title | Conversations with a name from Mansour, a title from Copilot, and none | The given name, the title, and the first message on one line | Self-check |
| E06-REQ-17, left out | An empty conversation, one of a subagent, and one that runs on GitHub's servers | None of them is listed | Self-check |
| E06-REQ-17, several pages | More conversations than Copilot sends at once | None is missing, and none shows twice | Self-check |
| E06-REQ-17, closed tab | Close a Copilot tab after an answer | Its conversation is at the top of the list | By hand in the app |
| E06-REQ-17, cannot be read | Copilot is not installed, signed out, or does not answer within 20 seconds | The notice names the account and the reason. Claude and Codex conversations show at once, without waiting for it | Self-check, and by hand |
| E06-REQ-17, never used | A Copilot account without any conversation | No row and no notice | Self-check |
| E06-REQ-17, no account | No Copilot account is set up, but `~/.copilot` holds conversations | They are not listed, and Copilot is not started | Self-check |
| E06-REQ-18 | Open last week's conversation from the terminal and ask for a word given before | It opens as a tab with its account, folder and messages, and Copilot knows the word | By hand in the app |
| E06-REQ-18, already open | Open a conversation that is open in a tab | That tab comes to the front | By hand in the app |
| E06-REQ-18, model and effort | Open a conversation that ran with another model | The tab shows its model and effort if Copilot reports them, and otherwise the default | By hand in the app |
| E06-REQ-18, long one | Open a very long conversation | The latest part shows with a note, and the app stays usable meanwhile | By hand in the app |
| E06-REQ-18, gone | Open one that was deleted in Copilot | The tab says that it cannot be continued and offers a new chat | By hand in the app |
| E06-REQ-18, used elsewhere | Open one that is in use in a terminal and send a message | Copilot's reason shows, and the message stays | By hand in the app |
| E06-REQ-19 | Press ⌘K, type a word of a Copilot title from another project, and press Return | It is found with logo, project and age, and opens | By hand in the app |
| E06-REQ-19, Show all | Click "Show all" in a project with Copilot conversations | They are among the others, by time | By hand in the app |
| E06-REQ-19, open tab | Search for a Copilot conversation that is open in a tab | It shows once, under "Open tabs" | Self-check |
| E06-REQ-19, speed | Search while the Copilot list is still being read | Results of the others show, with a sign that reading goes on | By hand in the app |
| Claude and Codex | Compare their lists and search results before and after this change | The same | By hand in the app |
| INV-1 | Search `~/.config/session-composer`, `~/.cache/agentpier` and AgentPier's own preferences for a made-up title | No match | By hand |
| INV-2 | Watch which files AgentPier opens while it lists | No sign-in file and no Keychain item | By hand |
| INV-6 | Open a conversation of the work account and ask for `$COPILOT_HOME` and the folder | Both belong to the tab | By hand in the app |
| INV-7 | Open three past Copilot conversations and wait one minute | No message is sent, and their ages do not change | By hand in the app |
| Installer and launcher | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent codex` | The installer finishes. The launcher opens with Codex chosen and shows no Copilot | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added. They use the messages recorded in the trial, with made-up text.

Verify: Find last week's Copilot conversation with search, open it, and continue it.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-copilot-accounts/epic-copilot-accounts.md, section Requirements
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-2062 (05 Search Palette)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-1478 (03 New Session, "Continue in")
- related — _bmad-output/initiative-desktop-app/tickets/epic-history-and-resume/tickets/story-past-conversations-in-each-project.md

## Notes

- Assumption: Conversations that run on GitHub's servers are left out, as the cloud conversations of Claude and Codex are.
- Known from the documentation, not tried: the connection can list conversations with folder, title and time of the last activity, if Copilot supports this part. `copilot sessions list --json` is a second way.
- Known, not tried: the files in `session-state` have no documented format, so AgentPier asks Copilot and does not read them.
