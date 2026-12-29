---
title: "Past Copilot conversations"
ticket: 3
status: built
interactive: true
review: "medium"
baseline_revision: "7f4e36dac65a19ba8a65fe5d06eee1afa5648360"
---

# Past Copilot conversations: result

Built: past Copilot conversations show under their project, on a new tab and in ⌘K. A reopened tab shows its title, model and effort.

## Verification & AC Proof

Paths are under `composer/Sources/AgentPier/`. "SC" is `swift run AgentPier --self-check`, passed three times. "Live" is Copilot CLI 1.0.129, asked by a probe or a temporary hook (removed), not the app window.

| ID | Implementation | Executed test | Observed result |
|---|---|---|---|
| E06-REQ-17 | `Workspace/PastConversations.swift:205` | SC. Live: 19 listed, 2 in this project | Listed. Rows, logo and age in the app: NOT VERIFIED |
| E06-REQ-17, folder | `Workspace/PastConversations.swift:150` | SC: subfolder and sibling worktree | Only the project folder |
| E06-REQ-17, title | `Workspace/PastConversations.swift:205` | SC: one line | A name given in Copilot: NOT VERIFIED |
| E06-REQ-17, left out | Copilot's own list | Live: an empty one is not listed. CLI marks all 19 `local` | Subagent and cloud: NOT VERIFIED |
| E06-REQ-17, several pages | `Workspace/PastConversations.swift:205` | SC: two pages with one repeat | None missing, none twice |
| E06-REQ-17, closed tab | Unchanged close path | None | NOT VERIFIED |
| E06-REQ-17, cannot be read | `Workspace/PastConversations.swift:206` | SC: not installed, refused, timeout, others show while Copilot waits | Holds. By hand: NOT VERIFIED |
| E06-REQ-17, never installed | `Workspace/PastConversations.swift:206` | SC | "Copilot is not installed." |
| E06-REQ-17, never used | Same reader | SC: empty list | No row, no failure |
| E06-REQ-18 | `Workspace/SessionHistory.swift:41` | SC. Live: title, 6 items, model and effort of a trial conversation | Opens with messages. Asking for a word in the app: NOT VERIFIED |
| E06-REQ-18, already open | Unchanged | SC: the key is among the open ones | In the app: NOT VERIFIED |
| E06-REQ-18, model and effort | `Workspace/SessionHistory.swift:62`, `Workspace/CopilotChat.swift:266` | SC, live read | Shown and saved. Without a choice, no model is sent. A send after reopen, live: NOT VERIFIED |
| E06-REQ-18, long one | Unchanged: latest 200 with a note, 20 s limit | None | NOT VERIFIED |
| E06-REQ-18, gone | Unchanged | SC: `-32002` | Reads as missing. In the app: NOT VERIFIED |
| E06-REQ-18, used elsewhere | Unchanged | None | NOT VERIFIED |
| E06-REQ-19 | `Workspace/SearchPalette.swift` unchanged, reads the same list | SC: search cases | Finding and opening a Copilot title in the app: NOT VERIFIED |
| E06-REQ-19, Show all | Same list | None | NOT VERIFIED |
| E06-REQ-19, open tab | Unchanged open-tab filter | SC: the key is among the open ones | Shown once in the palette: NOT VERIFIED |
| E06-REQ-19, speed | `Workspace/PastConversations.swift:83` | SC: projects are asked together | Sign in the app: NOT VERIFIED |
| E06-REQ-19, cannot be read | `Workspace/PastConversations.swift:62` | SC | Names Copilot and the reason |
| Claude and Codex | Their readers are unchanged | SC | Before and after by hand: NOT VERIFIED |
| INV-1 | The list stays in memory | Code reading | Search of the folders for a made-up title: NOT VERIFIED |
| INV-2 | AgentPier asks Copilot and reads none of its files | Code reading | Watching opened files: NOT VERIFIED |
| INV-6 | Tab folder and cleaned environment, unchanged | SC: token variables removed | `pwd` in a reopened tab: NOT VERIFIED |
| INV-7 | Listing and opening send no prompt | SC. Live: time unchanged after a load | Holds. Three tabs for a minute in the app: NOT VERIFIED |
| Installer and launcher | Unchanged | `./install.sh --yes --home "$(mktemp -d)"`, `./composer/scripts/build.sh --no-install` | Both finish. Launcher with `--agent codex`: NOT VERIFIED |
| Verify line of the story | | None | NOT VERIFIED |

## Decisions

- Ruling: a tab that has no saved model no longer sets Auto on an earlier conversation, so the conversation keeps its own. This also applies to restored tabs from 6.2. Cost if wrong: such a tab runs on the conversation's model, not Auto.
- Ruling: all projects that ask at the same time share one Copilot list request, because Copilot lists every folder at once. Cost if wrong: a list can be a few seconds old until the next refresh.

## Review

Level medium, one fresh reviewer, no findings and no rejected findings. Coverage gaps to check by hand: subagent and cloud conversations, a renamed title, a send after a restart with the reported model, and the list when signed out.
