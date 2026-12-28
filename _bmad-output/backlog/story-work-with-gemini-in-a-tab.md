---
id: 17
type: story
title: "Work with Gemini in a tab"
invariants: ["INV-2", "INV-3", "INV-5", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: false
hitl: false
risk: medium
---

# Work with Gemini in a tab

## Description

Mansour uses his Google AI Pro account for coding in AgentPier, beside Claude and Codex.

- **Today:** only the cmux toolbar has a Gemini button. The AgentPier app itself runs Claude and Codex.
- **When:** this is for the future. It is not part of the current build order, and it is not refined yet.

## Requirements

- **REQ-01 — Chat:** WHEN Mansour starts a session with his Gemini account, AgentPier shall run it in a tab in the chosen folder.
- **REQ-02 — Official CLI only:** AgentPier shall run Gemini only through Google's unmodified Antigravity CLI (`agy`).

## Invariants & Boundaries

- Binding invariants: `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder)
- Must not change: Claude and Codex accounts and tabs.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01, INV-6 | Start a Gemini session in a project and ask for the current folder | It answers with that project's folder | By hand in the app |
| REQ-02 | Look at the processes while a Gemini tab is open | The tab runs `agy` | By hand |

Verify: Start a Gemini session in a project and have it make a small code change.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- related — _bmad-output/backlog/story-add-an-account-in-settings.md
- plans and limits — https://antigravity.google/docs/plans
- what Google permits — https://antigravity.google/docs/faq
- Gemini CLI replaced — https://developers.googleblog.com/en/an-important-update-transitioning-gemini-cli-to-antigravity-cli/

## Notes

- Source: Mansour, 2026-12-28: he has a Gemini Pro account and wants Gemini added if it can be used for coding.
- Decision: 2026-12-28 — Backlog only, no refinement for now. Stated by Mansour.
- Checked 2026-12-28: Google AI Pro includes `agy`. Its limit refreshes every 5 hours, up to a weekly limit.
- Checked 2026-12-28: Google's FAQ permits a third-party UI over the unmodified CLI, for example through the Agent Client Protocol (`agy acp`) or headless mode. It prohibits using the account's tokens in other software; that can suspend Antigravity access.
- Checked 2026-12-28: the older `gemini` CLI stopped serving Google AI Pro on 2026-06-18. This Mac has both `gemini` 0.64.0 and `agy` 1.5.30.
- Finding: the cmux Gemini button starts `gemini` when it is installed and `agy` only otherwise (`cmux/cmux.base.json:44`), so on this Mac it starts the CLI that no longer serves Pro accounts.
- Open question: Is the Google account signed in to `agy` the Pro one? `agy usage` listed only a weekly limit, while Pro should also have a 5-hour limit. Owner: Mansour.
