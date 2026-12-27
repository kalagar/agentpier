---
id: 8
type: story
title: "The model menu lists the real versions"
invariants: ["INV-2", "INV-3", "INV-5", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: true
hitl: false
risk: low
---

# The model menu lists the real versions

## Description

The model menu shows the models and versions that Claude Code itself reports, so nobody has to type them into AgentPier again. Today the names are fixed text: the menu says "Opus 5.5" while Claude runs Opus 5.6.

- **Current:** each new chat gets the list again, for the account of that chat.
- **Choice:** older versions, such as Opus 5.5, can be chosen too.
- **It stays:** the chosen version is kept for new chats until Mansour picks another one.
- **Existing chats** keep the version they have.

## Requirements

- **REQ-01 — Live list:** WHEN Mansour opens a new chat with a Claude account, AgentPier shall get the model list from the installed Claude Code.
- **REQ-02 — Real names:** The model menu shall show each model with the name and version that Claude Code reports.
- **REQ-03 — Older versions:** The model menu shall offer the older versions that Claude Code reports, apart from the current ones.
- **REQ-04 — Same model runs:** WHEN Mansour starts a chat with a chosen version, AgentPier shall run that version.
- **REQ-05 — Own list:** AgentPier shall keep a separate model list for each account.
- **REQ-06 — No message:** AgentPier shall get the model list without sending a message to a model.
- **REQ-07 — List unavailable:** IF Claude Code does not report its models, THEN AgentPier shall show the last saved list of that account, marked as possibly outdated.
- **REQ-08 — Nothing saved:** IF there is no saved list either, THEN AgentPier shall show the model families without a version.
- **REQ-09 — Choice stays:** WHEN Mansour opens a new chat, AgentPier shall preselect the exact version that Mansour chose last for that account, in any project.
- **REQ-10 — No silent change:** WHEN Claude Code reports a newer version, AgentPier shall keep the chosen version.
- **REQ-11 — Old chats stay:** WHEN Mansour chooses another version for a new chat, AgentPier shall leave the version of every existing chat unchanged.
- **REQ-12 — Earlier choices:** WHEN a choice saved by an older AgentPier names only a family, such as "opus", AgentPier shall replace it with the exact version that the family stands for in the first live list.

## Invariants & Boundaries

- Binding invariants: `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder)
- Must not change: the live Codex model list, and the slash commands offered while typing.
- Out: Copilot models; owner: epic-copilot-accounts.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01, REQ-02 | Open a new chat, then the model menu; compare with `/model` in Claude Code | The same current models and versions; the footer says the list is live | By hand in the app |
| REQ-03 | Open "Older versions" with the mouse, then with the arrow keys and Return | The older versions appear and can be chosen | By hand in the app |
| REQ-04 | Start a chat with Opus 5.5 | The conversation file names `claude-opus-5-5` | By hand in the app |
| REQ-05 | Switch between both Claude accounts and Codex | Each shows its own list | By hand in the app |
| REQ-06 | Read the request that gets the list | It holds no user message | Code read |
| REQ-07 | Make `claude` unavailable after a list was saved, then open a new chat | The saved list, with a note that it may be outdated | Scratch app with a stub |
| REQ-08 | The same with no saved list | "Opus", "Sonnet", "Fable" and "Haiku" without a version | Scratch app with a stub |
| REQ-09 | Start a chat with Opus 5.6, restart AgentPier, then open a new chat | Opus 5.6 is selected | By hand in the app |
| REQ-09, projects | Use Opus 5.5 in project A, then start a chat with Opus 5.6 in project B; open a new chat in A | Opus 5.6 is selected | By hand in the app |
| REQ-11 | After that, restart AgentPier and continue the old chat in A | It still runs Opus 5.5 | By hand in the app |
| REQ-10 | Choose the current Opus, then let a stub report a newer one as `opus`; start a new chat | The older version is still selected and is the one started; the newer one is in the menu | Scratch app with a stub |
| REQ-09, picking | Pick Opus 5.5 in a new chat, close it without a message, open another new chat | Opus 5.5 is selected | By hand in the app |
| REQ-12 | Start with saved preferences that hold `opus`, and open a new chat | The menu marks the current Opus, and the exact name is saved | Self-check |
| INV-3 | Compare the agents' settings files before and after | Unchanged | By hand |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`, then choose a model in the launcher and in `agentpier --cli` | All work | By hand |

Verify: Choose Opus 5.5 in a new chat, send a message, and see that Opus 5.5 answered.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants

## Notes

- Source: Mansour, in chat, 2026-12-27: Opus 5.6 is missing in AgentPier; versions must come from the provider for each new chat, and switching between versions must be possible.
- Decision: 2026-12-27 — Mansour approved the ticket and asked to build it now, before the open stories of the epics.
- Checked: the `initialize` reply of Claude Code 2.1.358 lists the models, versions, efforts and older versions of the account. It took 0.3 to 1.3 seconds.
- For the builder: a first version is on the branch `feat/live-model-menu`, also on GitHub. It has no PR yet. REQ-09 to REQ-11 are not built yet.
- Checked, first version alone: it builds, the self-check passes (also with the file attachments), both Claude accounts and Codex return live lists, and images of the menu look right. Claude Code itself ran Opus 5.5 when asked for it.
- Not checked: the menu in the running app, the keyboard, the launcher, `--cli`, and a missing list.
- Decision: 2026-12-27 — A choice is an exact version. After picking 5.6, new chats stay on 5.6 until Mansour picks 5.7.
- For the builder: the first version does not do this yet. It saves the alias `opus`, which moves on with each release; the full name is in `resolvedID`.
- Decision: 2026-12-27 — Approved with the ticket: "Default" still follows the account's own setting, so it can move to a newer version.
- Decision: 2026-12-27 — A choice counts for all new chats, in every project. Existing chats keep their version.
- Decision: 2026-12-27 — Approved with the ticket: each account has its own choice, because Claude and Codex have different models.
- For the builder: today the last choice of a project wins over the last choice of the account (`PreferencesStore.preference`).
- Assumption: picking a version counts at once, also when no message follows, because Mansour said "when I pick 5.6 right now".
- Assumption: effort is still remembered per project, as today. An effort that the chosen version does not have is dropped.
