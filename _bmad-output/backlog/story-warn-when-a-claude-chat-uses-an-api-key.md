---
id: 21
type: story
title: "Warn me when a Claude chat would use an API key instead of my plan"
invariants: ["INV-2", "INV-3", "INV-5"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: false
hitl: false
risk: medium
---

# Warn me when a Claude chat would use an API key instead of my plan

## Description

A Claude chat in AgentPier tells Mansour when it is billed to an API key and not to his Claude plan.

- **Why:** Claude Code uses the key in `ANTHROPIC_API_KEY` when one is set, and Anthropic then charges API rates. This can happen without Mansour noticing.
- **Today:** AgentPier shows the email and plan of an account in Settings. It neither removes nor mentions an API key.

## Requirements

- **REQ-01 — Warn:** WHEN Claude reports that a chat uses an API key, AgentPier shall show a warning in that chat.
- **REQ-02 — Name the source:** WHEN AgentPier shows the warning, AgentPier shall name the source of the key that Claude reports.
- **REQ-03 — Quiet on a plan:** IF Claude reports no API key, THEN AgentPier shall show no warning.
- **REQ-04 — Key stays hidden:** AgentPier shall not show, store or log the key itself.

## Invariants & Boundaries

- Binding invariants: `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-5` (Launcher keeps working)
- Must not change: which sign-in or key Claude uses.
- Out: Codex API keys, and warnings about usage credits.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01, REQ-02 | Simulate a Claude start message that reports the key source `ANTHROPIC_API_KEY` | The chat shows the warning with that name | Self-check |
| REQ-03 | Simulate a Claude start message that reports no key | No warning | Self-check |
| REQ-04 | Start a chat with a made-up key in the environment, then search the app's preferences and logs for it | The key is not found | By hand |
| INV-2, INV-3 | Compare the account's settings files and sign-in state before and after | Unchanged | By hand |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`, then open the launcher | Both work | By hand |

Verify: Start AgentPier with a made-up `ANTHROPIC_API_KEY`, open a Claude chat and see the warning. Remove the key, start again and see no warning.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- billing — https://support.claude.com/en/articles/11145838-use-claude-code-with-your-pro-or-max-plan
- example — https://github.com/kalagar/Maestro/blob/0e3548696be925b9201f890bca3060067983dab9/apps/server/src/provider/ClaudeProvider.ts (labels such an account "Claude API Key")

## Notes

- Source: billing check for `claude -p`, approved by Mansour, 2026-12-28.
- Assumption: Claude's start message carries the key source (`apiKeySource`), as Maestro's code reads it. Not tried in AgentPier yet.
- Assumption: Side chats show the warning too.
- Checked: AgentPier starts Claude through a login shell, so a key set only in a shell profile also counts. The sign-in check in Settings does not use that shell and could miss it.
- Decision: 2026-12-31 — The warning appears before the first message is sent. Claude's `initialize` reply carries `account.apiKeySource` without a model call, checked with a made-up key on Claude Code 2.1.358. Chosen by Mansour.
- Decision: 2026-12-31 — One line in the warning colour above the message box, no Figma design first. Chosen by Mansour.
