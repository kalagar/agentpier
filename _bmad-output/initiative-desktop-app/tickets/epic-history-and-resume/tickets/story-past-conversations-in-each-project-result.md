---
title: "Past conversations in each project"
ticket: 1
status: built
interactive: true
review: "medium"
baseline_revision: "cf4135177987c86436fd8a264175c0df38c31ee4"
---

# Past conversations in each project: result

## How it was checked

"Self-check" is `cd composer && swift run AgentPier --self-check`; the cases are `checkPast`, `checkPastLists` and `checkPastTabs` in `Workspace/SelfCheck.swift`. "Live" is a scratch copy of the app with its own home folder, made-up conversations and stub agents. A driver in that copy, which is not in the repository, sent clicks and keys and took screenshots. Most live runs were made before the review fixes; double click, closing, opening and the arrow keys were run again after them. Source paths are relative to `composer/Sources/AgentPier/`.

## Verification & AC Proof

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| E03-REQ-01 | `Workspace/PastList.swift:5` | Live | Three rows, newest first, below the project |
| E03-REQ-01, few or none | `Workspace/PastList.swift:5` | Live | Two rows; without any, no "Earlier" heading. The notice of a failing account still shows |
| E03-REQ-01, other project | `Workspace/WorkspaceView.swift:31` | Live, click on another project | Its own list opens, the other one is gone |
| E03-REQ-01, slow list | `Workspace/PastConversations.swift:106` | Reading runs in a detached task (code) | Typing and switching during a slow read: NOT VERIFIED |
| E03-REQ-01, quick change | `Workspace/PastConversations.swift:58` | Self-check: lists are kept by project | Correct for two projects. Quick clicks on three: NOT VERIFIED |
| E03-REQ-02 | `Workspace/PastList.swift:75` | Live, compared by eye with the Figma values | Logo, one line of title, age. The long title is shortened, the age is not |
| E03-REQ-02, title | `Workspace/PastConversations.swift:294` | Self-check | Given name, agent name, first message on one line |
| E03-REQ-02, age | `Projects/Project.swift:53` | Self-check | All seven ages as in the ticket |
| E03-REQ-02, time of last message | `Workspace/PastConversations.swift:294` | Self-check | Keeps the old time |
| E03-REQ-03 | `Workspace/PastConversations.swift:106` | Live, two Claude and one Codex stub account | Rows of each with its logo. A new conversation with each real account: NOT VERIFIED |
| E03-REQ-03, removed account | `Workspace/PastConversations.swift:58` | Self-check | The account is not read, no error |
| E03-REQ-04, terminal | `Workspace/WorkspaceController.swift:195` | None with real agents | NOT VERIFIED |
| E03-REQ-04, official apps | `Workspace/PastConversations.swift:143` | None by hand | NOT VERIFIED |
| E03-REQ-04, AgentPier | `Workspace/PastConversations.swift:143` | Source kinds include the app server (code) | NOT VERIFIED |
| E03-REQ-05 | `Workspace/PastConversations.swift:214` | Self-check; live | The subfolder conversation is not listed. A real worktree: NOT VERIFIED |
| E03-REQ-05, folder changed on the way | `Workspace/PastConversations.swift:294` | Self-check | Listed only where it began |
| E03-REQ-05, similar names | `Workspace/PastConversations.swift:214` | Self-check | Each lists only its own |
| E03-REQ-05, two spellings | `Workspace/PastConversations.swift:118` | Self-check | Found through a link and in upper case |
| E03-REQ-06, subagents | `Workspace/PastConversations.swift:214` | Self-check | No row for a subagent. With real agents: NOT VERIFIED |
| E03-REQ-06, archived | `Workspace/PastConversations.swift:271` | Self-check with a made-up mark of the Claude app | Gone with the mark, back without it. Archiving in the real apps: NOT VERIFIED |
| E03-REQ-06, empty | `Workspace/PastConversations.swift:161` | Self-check | Not listed. A Codex turn that only used a tool is listed |
| E03-REQ-07 | `Workspace/WorkspaceController.swift:179` | Live, Claude and Codex tab with stub agents | Listed again, in the order of the last message |
| E03-REQ-07, while working | `Workspace/WorkspaceController.swift:179` | None | NOT VERIFIED |
| E03-REQ-07, after a restart | `Workspace/WorkspaceController.swift:195` | Live: close, quit, start, click | Opens with its messages. Continuing with a real agent: NOT VERIFIED |
| E03-REQ-07, open tabs | `Workspace/PastList.swift:5` | Live | Open conversations are not listed |
| E03-REQ-08 | `Workspace/WorkspaceView.swift:164` | Live | "Continue in acme-api" and the same three rows |
| E03-REQ-08, first message | `Workspace/WorkspaceView.swift:164` | Live | Gone after the first message |
| E03-REQ-08, none | `Workspace/WorkspaceView.swift:164` | Live | No heading |
| E03-REQ-09 | `Workspace/WorkspaceController.swift:195` | Live, second Claude account | Opens with that account and its messages. With a Codex tab in front: NOT VERIFIED |
| E03-REQ-09, empty tab in front | `Workspace/WorkspaceController.swift:195` | Self-check; live | The conversation takes the tab |
| E03-REQ-09, text in front | `Workspace/WorkspaceController.swift:195` | Self-check; live | A new tab opens, the words stay |
| E03-REQ-09, model and effort | `Workspace/WorkspaceController.swift:195` | Self-check; live, saved tab | Own model and effort, or none. A sent message: NOT VERIFIED |
| E03-REQ-09, gone | `Workspace/WorkspaceController.swift:315` | Live, file deleted after the list was read | "This conversation is no longer available." with New Chat; the row is gone |
| E03-REQ-09, folder missing | `Workspace/WorkspaceController.swift:195` | Live | Messages show; sending is refused with "Folder not found" |
| E03-REQ-10 | `Workspace/PastList.swift:36` | Live, double click | One tab |
| E03-REQ-10, restored tab | `Workspace/WorkspaceController.swift:195` | Self-check | The tab comes to the front with its unsent text |
| E03-REQ-11 | `Workspace/WorkspaceView.swift:81` | Live, new message written to a file, then activation | At the top with "Now". A real terminal conversation: NOT VERIFIED |
| E03-REQ-11, calm | `Workspace/PastConversations.swift:58` | Live, ten activation events; self-check | No `codex` process stays. Flicker when switching real apps: NOT VERIFIED |
| E03-REQ-12, Codex | `Workspace/PastConversations.swift:51` | Self-check; live | The notice names the account and the reason, the others show |
| E03-REQ-12, Claude | `Workspace/PastConversations.swift:214` | Self-check | Reports a failure for this account |
| E03-REQ-12, no answer | `Workspace/PastConversations.swift:143` | Self-check with a limit of 0.5 s | Fails in time, no process stays. The default is 20 s; waiting it out: NOT VERIFIED |
| E03-REQ-12, damaged file | `Workspace/PastConversations.swift:294` | Self-check | Readable ones are listed, no failure |
| E03-REQ-12, new account | `Workspace/PastConversations.swift:106` | Self-check for Claude | No row, no failure. Codex: NOT VERIFIED |
| E03-REQ-13 | `Workspace/PastConversations.swift:22` | Titles searched in the files of the scratch home and its preferences | No match |
| Many conversations | `Workspace/PastConversations.swift:214` | Read-only release measurement on 541 conversations, before the review fixes | Claude 1.1 s cold, 0.1 s warm; first Codex list 1.2 s. In the window: NOT VERIFIED |
| Keyboard and VoiceOver | `Workspace/PastList.swift:46` | Live with posted key events | → ↑ ↓ ← and ↩ work in the sidebar; Tab and ↩ under "Continue in" with Full Keyboard Access. VoiceOver: NOT VERIFIED |
| INV-1 | `Workspace/PastConversations.swift:22` | Message words searched in the same places | No match |
| INV-2 | `Workspace/PastConversations.swift:106` | Code read | Only conversation files, archive marks and `settings.json` are opened. Watching the opened files: NOT VERIFIED |
| INV-3 | `Workspace/PastConversations.swift:106` | Checksums of the made-up agent files before and after | Unchanged. The real settings and marks: NOT VERIFIED |
| INV-4 | `Workspace/WorkspaceController.swift:195` | None | NOT VERIFIED |
| INV-5 | no change | `./install.sh --yes --home "$(mktemp -d)"`; `./composer/scripts/build.sh --no-install`; scratch copy with `--agent codex` | Exit 0 twice; the launcher process starts. Its window and starting a session: NOT VERIFIED |
| INV-6 | `Workspace/SessionStore.swift:338` | Self-check: same id in two accounts | They stay separate. `$CODEX_HOME` with a real account: NOT VERIFIED |
| INV-7 | `Workspace/WorkspaceController.swift:195` | Self-check | Opening starts no chat. Five for one minute: NOT VERIFIED |
| OKR-1 | whole change | Daily use by Mansour | NOT VERIFIED |
| OKR-2 | whole change | Daily use by Mansour | NOT VERIFIED |

## Rulings

- Ruling: failure notices show only in the sidebar - Figma draws no place for them.
- Ruling: hours show until 6 h, also across midnight, then "Yesterday", weekday or date - dates follow the system language.
- Ruling: opening the conversation of a closed tab brings back its unsent text and takes it from ⇧⌘T - otherwise it could be open twice.
- Ruling: accounts without a `sessions` or `projects` folder count as unused.
- Ruling: → goes from a project to its conversations, ← comes back - Tab skips rows in a macOS list.
- Ruling: a conversation keeps the 1M context if the account's default model has it - Claude does not record it in the conversation.

## Review

Level: medium, one independent reviewer, two passes. Verdict: four findings, all confirmed and fixed; none rejected. The fixes were tested, but not reviewed again.

- Fixed: a Codex conversation stopped before its first text was not listed.
- Fixed: a `projects` folder that is a link made the account fail.
- Fixed: the same conversation id in two accounts could open under the wrong one.
- Fixed: conversations from AgentPier's own terminals appeared only after switching. Not tested live.
- Fixed, from an open point: a reopened Claude conversation lost the 1M context. Tested by self-check, not with a real agent.
- Open: a Codex older than 0.180.0 may reject the sort order; the account then shows a notice.
- Open: arrow keys under "Continue in" with several new tabs.
