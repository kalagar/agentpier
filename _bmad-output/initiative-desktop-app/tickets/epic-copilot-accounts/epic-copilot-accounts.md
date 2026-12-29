---
type: epic
title: "Copilot accounts"
parent: initiative-desktop-app
covers: ["CAP-7"]
okrs: []
invariants: ["INV-1", "INV-2", "INV-3", "INV-4", "INV-5", "INV-6", "INV-7"]
sources: ["_bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md"]
companions: []
after: []
refined: true
risk: medium
status: in-progress
---

# Copilot accounts

## Description

GitHub Copilot becomes the third agent in AgentPier, beside Claude and Codex. Mansour chooses a Copilot account for a tab, chats with it, and answers its approvals the same way. A short trial comes first, because GitHub does not document whether a personal and a work account can run at the same time.

## Outcome

A Copilot account is chosen and used like any other account. This epic moves no OKR, so it is built last.

## Invariants

- **INV-1 — No stored prompts:** AgentPier shall not store prompt text in preferences.
- **INV-2 — Hands off logins:** AgentPier shall not directly read or change tokens, Keychain items or `.claude.json`. Sign-in and sign-out go through each CLI.
- **INV-3 — Agent settings are read-only:** The app shall not write to agent settings files.
- **INV-4 — Close is safe:** IF the app closes while an agent is working, THEN AgentPier shall reopen the same tabs and offer to resume each conversation.
- **INV-5 — Launcher keeps working:** Every epic shall leave the cmux launcher and installer working.
- **INV-6 — Right account, right folder:** A chat shall run only under the account and folder its tab shows.
- **INV-7 — Resume waits for you:** Resuming a conversation shall not send a message or run a command until Mansour presses Return.

## Requirements

**Accounts**

- **E06-REQ-01 — Choose Copilot:** AgentPier shall list the Copilot account in the account menu of a new session.
- **E06-REQ-03 — Sign in and out:** WHEN Mansour chooses to sign the Copilot account in or out, AgentPier shall open the Copilot CLI in the sign-in window.
- **E06-REQ-04 — Sign-in state:** The Accounts window shall show whether the Copilot account is signed in.
- **E06-REQ-06 — CLI missing:** IF the Copilot CLI is not installed, THEN AgentPier shall say so in the new session view.
- **E06-REQ-07 — Not allowed:** IF GitHub refuses the account, THEN AgentPier shall show GitHub's reason in the tab.

**Chat**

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

**Past conversations**

- **E06-REQ-17 — History:** AgentPier shall list past Copilot conversations under their project.
- **E06-REQ-18 — Reopen:** WHEN Mansour opens a past Copilot conversation, AgentPier shall open it as a tab.
- **E06-REQ-19 — Search:** The search palette shall find Copilot conversations by title.

## Story Coverage Matrix

| Story | Chunky Vertical Slice | Requirements Covered | Binding Invariants | OKRs Moved |
|---|---|---|---|---|
| **S1** | Trial: can two Copilot accounts run side by side? | None; it settled the chat connection | INV-2 | None |
| **S2** | Work with Copilot in a tab | E06-REQ-01, 03, 04, 06 to 16, 20 | INV-1 to INV-7 | None |
| **S3** | Past Copilot conversations | E06-REQ-17 to E06-REQ-19 | INV-1, INV-2, INV-6, INV-7 | None |

## Done when

- A Copilot tab runs beside a Claude tab in one project.
- A command that Copilot wants to run waits for Mansour's answer.
- A Copilot tab is back with its conversation after a restart.
- The cmux launcher and installer still work, with and without a Copilot account (INV-5).

## Boundaries

- Non-goal: Copilot in the cmux toolbar and launcher.
- Non-goal: suggested replies, pasted images and file mentions in Copilot tabs, until there is a concrete need.
- Non-goal: passing a GitHub token to Copilot. The sign-in stays with its CLI (INV-2).
- Non-goal: installing the Copilot CLI for Mansour.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Capabilities
- prd — _bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md, section E06: Copilot accounts
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-1478 (03 New Session: account menu)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-2605 (08 Accounts Settings)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=11-342 (Approval Card)
- docs — https://docs.github.com/en/copilot/reference/copilot-cli-reference/acp-server
- docs — https://docs.github.com/en/copilot/how-tos/copilot-cli/set-up-copilot-cli/authenticate-copilot-cli
- docs — https://docs.github.com/en/copilot/reference/copilot-cli-reference/cli-config-dir-reference
- docs — https://github.com/github/copilot-cli/blob/main/changelog.md

## Notes

- Decision: 2026-12-26 — Figma is the source of truth for all UI and UX. Stated by Mansour.
- Decision: 2026-12-26 — Mansour has a personal and a work Copilot account and wants both. With one account, S1 shrinks to the check of the chat connection.
- Decision: 2026-12-26 — The cmux toolbar and launcher leave out Copilot. Today they treat every account that is not Claude as Codex.
- Decision: 2026-12-26 — The first version has no suggested replies, pasted images or file mentions.
- Decision: 2026-12-26 — The trial comes first. S2 also waits for "Codex asks first" (2.2), and S3 for "Find anything with ⌘K" (3.2).
- Decision: 2026-12-26 — The accounts are "Copilot" and "Copilot Work", both with the logo and purple of Figma's frame 03c, and shortcuts after the last Codex account. Confirmed by Mansour, like the next two.
- Decision: 2026-12-26 — Stop also ends a running command, as in Codex tabs.
- Decision: 2026-12-26 — S2 and S3 have test cases but stay drafts until S1 has its result.
- Decision: 2026-12-27 — Mansour can select the permission level in Copilot tabs too, from Copilot's own levels. Stated by Mansour.
- Decision: 2026-12-29 — Agent Client Protocol (ACP) is the shared route for Copilot and Antigravity. Claude and Codex keep their own connections. Antigravity stays outside this epic and has no epic yet. Stated by Mansour.
- Open question: Which permission levels does Copilot offer over ACP? The CLI shows ask, assisted and allow all; the trial did not list them. Story 6.2 reads them.
- Known from GitHub's documentation: the sign-in is saved in the Keychain under one name, and the CLI remembers the last used account. `COPILOT_HOME` moves settings and conversations; whether it separates sign-ins is not documented.
- Known from GitHub's changelog: since 1.0.129 (2026-12-18), switching the account in one session leaves other sessions on theirs. How to choose the account at the start is open.
- Known from the same sources, not tried: the Copilot connection (Agent Client Protocol) is in public preview. It has approvals, stop, model and effort choice, diffs and loading earlier conversations.
- Known from GitHub's documentation, read 2026-12-26, not tried: without a sign-in of its own, Copilot uses the variables `COPILOT_GITHUB_TOKEN`, `GH_TOKEN` or `GITHUB_TOKEN`, and in the end the account of the `gh` command. A tab could so run under the wrong account (INV-6). The variables even come before the saved sign-in.
- Known, not tried: signing out (`/logout`) and asking who is signed in (`/user`) are documented only inside Copilot's own terminal window, not as commands for other programs. S1 looks for a way.
- Known, not tried: Stop ends the turn, but commands in the background go on (since 1.0.107). A message can join a running turn (1.0.125). `copilot sessions list --json` lists conversations (1.0.125).
- Known from T3 Code's documentation, read 2026-12-29, not tried: its Copilot providers that use the same login are signed out together, and a second account for one provider needs a pasted GitHub token (https://github.com/pingdotgg/t3code/blob/b0dc0ad5941290fa55b425a28e7340b7c7b41818/docs/user/providers-copilot.md). This epic rules out passing a token, so E06-REQ-05 may not be possible as written. S1 still decides.
- Known from T3 Code's source and documentation, read 2026-12-29, not tried: it runs Antigravity over ACP (`agy acp`, https://github.com/pingdotgg/t3code/blob/b0dc0ad5941290fa55b425a28e7340b7c7b41818/docs/user/providers-antigravity.md). For Copilot it uses GitHub's Copilot SDK, and also accepts Copilot as a general ACP agent.
- For the builder: tool filters and effort are fixed when Copilot's server starts, so each tab may need its own process.
- Checked 2026-12-29: Copilot CLI 1.0.129 is installed. It has `copilot login`; sign-out is `/logout` inside Copilot; no status command was found.
- Decision: 2026-12-29 — One Copilot account. E06-REQ-02 (installer question) and E06-REQ-05 (side by side) are dropped. This replaces the 2026-12-26 decisions on two accounts and their names. Stated by Mansour.
- Decision: 2026-12-29 — Sign-in stays in story 6.2. Sign out opens Copilot in the sign-in window, where Mansour types /logout. Stated by Mansour.
