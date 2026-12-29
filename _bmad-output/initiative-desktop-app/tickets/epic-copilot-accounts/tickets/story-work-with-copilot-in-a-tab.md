---
id: 2
type: story
title: "Work with Copilot in a tab"
parent: epic-copilot-accounts
covers: ["E06-REQ-01", "E06-REQ-03", "E06-REQ-04", "E06-REQ-06", "E06-REQ-07", "E06-REQ-08", "E06-REQ-09", "E06-REQ-10", "E06-REQ-11", "E06-REQ-12", "E06-REQ-13", "E06-REQ-14", "E06-REQ-15", "E06-REQ-16", "E06-REQ-20"]
okrs: []
invariants: ["INV-1", "INV-2", "INV-3", "INV-4", "INV-5", "INV-6", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-copilot-accounts/epic-copilot-accounts.md"]
after: [1, "2.2"]
refined: true
hitl: false
risk: high
---

# Work with Copilot in a tab

## Description

Mansour chooses Copilot for a tab, signs it in from AgentPier, and works with it as with Claude or Codex.

Part of this is built (commit f1fa529): the account choice, chat, approvals, Stop, restore and leaving Copilot out of cmux. Still to build: sign-in and its state, model and effort lists, permission levels, and earlier messages on reopen.

- **Not included:** a second Copilot account, an installer question, Copilot in cmux, suggested replies, images and file mentions.

## Requirements

- **E06-REQ-01 — Choose Copilot:** AgentPier shall list the Copilot account in the account menu of a new session.
- **E06-REQ-03 — Sign in and out:** WHEN Mansour chooses to sign the Copilot account in or out, AgentPier shall open the Copilot CLI in the sign-in window.
- **E06-REQ-04 — Sign-in state:** The Accounts window shall show whether the Copilot account is signed in.
- **E06-REQ-06 — CLI missing:** IF the Copilot CLI is not installed, THEN AgentPier shall say so in the new session view.
- **E06-REQ-07 — Not allowed:** IF GitHub refuses the account, THEN AgentPier shall show GitHub's reason in the tab.
- **E06-REQ-08 — Live text:** WHILE Copilot writes an answer, AgentPier shall show the text as it arrives.
- **E06-REQ-09 — Same choices:** AgentPier shall run each Copilot tab with the account, model, effort and folder shown in that tab.
- **E06-REQ-10 — Stop:** WHEN Mansour presses Stop, AgentPier shall end the current Copilot turn.
- **E06-REQ-11 — Ask first:** WHEN Copilot requests an approval, AgentPier shall show the approval card in its tab.
- **E06-REQ-12 — Pass on the answer:** WHEN Mansour answers an approval, AgentPier shall send that answer to Copilot.
- **E06-REQ-13 — Unknown request:** IF Copilot sends a request that AgentPier does not support, THEN AgentPier shall refuse it.
- **E06-REQ-14 — Connection lost:** IF the Copilot process ends during a turn, THEN AgentPier shall show the reason in its tab.
- **E06-REQ-15 — After a restart:** WHEN AgentPier opens again, AgentPier shall restore each Copilot tab with its conversation.
- **E06-REQ-16 — Launcher:** The cmux toolbar and launcher shall leave out Copilot accounts.
- **E06-REQ-20 — Permission level:** WHEN Mansour picks a permission level in a Copilot tab, AgentPier shall run that tab with it.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-4` (Close is safe), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: Claude and Codex tabs, the approval card, and Mansour's `gh` sign-in.
- AgentPier never passes a token on. It starts Copilot without the variables that would replace the saved sign-in.

## Verification

To build:

| Case | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E06-REQ-03, in | Choose Sign in for Copilot | Copilot's own sign-in runs in the sign-in window; then the state is "Signed in" | By hand |
| E06-REQ-03, out | Choose Sign out, type `/logout` as the note says, close the window | The state is "Signed out"; `gh` is still signed in | By hand |
| E06-REQ-03, given up | Close the window halfway | The state does not change; no Copilot process stays | By hand |
| E06-REQ-04, cannot tell | The check fails or takes longer than 15 seconds | "Could not check", never "Signed in" | Self-check |
| E06-REQ-04, only gh | Copilot signed out, `gh` signed in | "Signed out" | By hand |
| E06-REQ-09, lists | Open the model and effort menus | What Copilot offers, with "Auto"; effort only for models that have it | By hand |
| E06-REQ-09, model gone | A saved model is no longer offered | The tab says so before anything is sent | Self-check |
| E06-REQ-15, messages | Quit, reopen, wait | Earlier messages show once, without sending anything (INV-7) | Self-check, and by hand |
| E06-REQ-20 | Pick each level, then ask for a file change | Copilot asks, or does not ask, as the level says | By hand in a test project |

Built, confirm it still holds:

| Case | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E06-REQ-01 | Open the account menu of a new tab | Copilot shows after Claude and Codex | By hand |
| E06-REQ-06 | No Copilot CLI | The tab says to install it; the text stays | By hand |
| E06-REQ-07 | GitHub refuses the account | GitHub's own words show; the message is back in the box | Self-check |
| E06-REQ-08 | Ask for a long answer with a file read and a command | Text arrives live; each tool shows as a card | By hand |
| E06-REQ-10 | Press Stop while `sleep 60` runs, then send again | The command ends; the same conversation goes on | By hand |
| E06-REQ-11, 12 | Allow one request, deny another | Nothing happens before the answer; only the allowed one is done | By hand |
| E06-REQ-13 | An unsupported request | It is refused and the turn goes on | Self-check |
| E06-REQ-14 | End the Copilot process during an answer | "Stopped" with the reason; written text stays | By hand |
| E06-REQ-16 | `./install.sh --yes --home "$(mktemp -d)"`, then look at the cmux files | No Copilot entry (INV-5) | By hand |
| INV-3 | Compare `~/.copilot` settings before and after a chat | AgentPier wrote to none of them | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`.

Verify: Sign in from AgentPier, open a Copilot tab beside a Claude tab, pick a model and a level, answer an approval, restart, and continue.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-copilot-accounts/epic-copilot-accounts.md, section Requirements
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-1478 (03 New Session: account menu)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-2605 (08 Accounts Settings)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=11-342 (Approval Card)
- related — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/tickets/story-each-tab-follows-its-provider.md
- docs — https://docs.github.com/en/copilot/reference/copilot-cli-reference/acp-server
- docs — https://agentclientprotocol.com/protocol/tool-calls

## Notes

- Decision: 2026-12-29 — One Copilot account. E06-REQ-02 (installer question) and E06-REQ-05 (side by side) are dropped. This replaces the 2026-12-26 decisions on two accounts and their names. Stated by Mansour.
- Decision: 2026-12-29 — Sign-in stays in story 6.2. Sign out opens Copilot in the sign-in window, where Mansour types /logout. Stated by Mansour.
- Decision: 2026-12-26 — Stop also ends a running command, as in a Codex tab.
- Decision: 2026-12-29 — Approved by Mansour. The sign-in state comes from whether Copilot's chat connection reports that sign-in is required. No status command was found, and AgentPier reads no sign-in file (INV-2).
- Decision: 2026-12-29 — Approved by Mansour. The line in the Accounts window becomes "Sign-in runs through Claude Code, Codex and Copilot."
- Open question: Which permission levels does Copilot offer over ACP? The builder reads them first.
- High-risk check: with a signed-out Copilot and a signed-in `gh`, no answer arrives.
- For the builder: many places treat every account that is not Claude as Codex, such as sign-in and sign-out.
