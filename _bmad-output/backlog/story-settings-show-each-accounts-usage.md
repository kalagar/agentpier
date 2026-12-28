---
id: 1
type: story
title: "Settings show each account's usage"
invariants: ["INV-2", "INV-3", "INV-5", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: true
hitl: false
risk: low
---

# Settings show each account's usage

## Description

Mansour opens Settings and sees how much of its limits each account has used, as bars in the account's row.

- **Usage:** each signed-in account shows its limits, the part used and when each limit resets.
- **Page:** today's settings page (Figma frame 08d) stays as it is. Only the usage is added.

## Requirements

- **REQ-01 — Usage per account:** WHEN Mansour opens Settings, AgentPier shall show the usage of each signed-in account.
- **REQ-02 — Limits:** AgentPier shall show the percentage used of each limit the provider reports for the account.
- **REQ-03 — Reset:** AgentPier shall show the reset time of each limit for which the provider reports one.
- **REQ-04 — Refresh:** WHEN Mansour clicks Refresh, AgentPier shall read the usage of each signed-in account again.
- **REQ-05 — Usage unavailable:** IF the usage of an account cannot be read, THEN AgentPier shall say so on that account.
- **REQ-06 — Signed out:** WHILE an account is signed out, AgentPier shall show no usage for it.
- **REQ-07 — Usage in the row:** AgentPier shall show the usage below the account's name in its row, with the bars, texts and warning of Figma frame 08a.
- **REQ-08 — Reading:** WHILE the usage of an account is read for the first time, AgentPier shall show "Reading usage…" in its row.

## Invariants & Boundaries

- Binding invariants: `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder)
- Must not change: zoom in the settings window.
- Must not change: the title, colour button, sign-in state and buttons of today's page.
- Must not change: the `/usage` window in a chat.
- Out: the "Accounts" tab, the account folders and the note about passwords in frame 08a.
- Out: the "Add Account" button; owner: "Add an account in Settings".
- Out: what used the plan (skills, plugins, subagents); it stays in the `/usage` window.
- Out: Copilot accounts; owner: epic-copilot-accounts.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01 | Open Settings with two Claude accounts and one Codex account signed in | Each account shows its own usage | By hand in the app |
| REQ-02 | Compare each account with the usage its own CLI shows at the same time | The same limits and percentages | By hand |
| REQ-03 | Compare the reset times in the same way | The same times, in the Mac's time zone | By hand |
| REQ-04 | Use an account, then click Refresh | Its usage is up to date | By hand in the app |
| REQ-05 | Open Settings without a network connection | Each account says that its usage is not available; no old or zero value passes for the current one | By hand in the app |
| REQ-06 | Look at an account that is signed out | "Signed out" and no usage | By hand in the app |
| REQ-07 | Compare the usage in a row with frame 08a, with one limit nearly used up | Bars, texts and the warning match | By hand in the app |
| REQ-07, unchanged page | Compare the rest of the page with frame 08d; choose a colour; zoom in and out | Same as before; nothing is cut off | By hand in the app |
| REQ-08 | Open Settings and watch a signed-in account | "Reading usage…", then its usage | By hand in the app |
| INV-2 | Read the code that gets the usage | It opens no token, Keychain item or `.claude.json` | Code read |
| INV-3 | Compare the agents' settings files before and after opening Settings and clicking Refresh | Unchanged | By hand |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`, then open the launcher | Both work | By hand |
| INV-6 | Compare two accounts of one provider with different usage | Neither shows the other's values | By hand in the app |

Verify: Open Settings and compare the usage of every account with what its own CLI reports.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=41-1724 (08d Accounts Settings / Colour Choice: today's page, which stays)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=35-1997 (08a Accounts Settings / Usage: only the usage in each row counts)

## Notes

- Source: Mansour, by voice, 2026-12-27: the settings page should be enhanced and improved, and must show the usage of each account.
- Decision: 2026-12-28 — Build it now. Replaces "a ticket for the future" of 2026-12-27.
- Decision: 2026-12-28 — Keep today's page and add only the usage bars to each row. Replaces matching frame 08.
- Decision: 2026-12-28 — "Usage" means the plan limits on the Figma card: 5-hour limit and weekly limit, each with percentage used and reset. Not tokens or cost.
- Answered in Figma, 2026-12-27: usage goes in each account's row, and an account without usage says "Usage is not available right now." (frame 08a).
- Decision: 2026-12-28 — "Reading usage…" is the loading text, as in the `/usage` window. Figma's frame 08a does not show loading.
- Answered in code, 2026-12-28: commit c925782 (#27) reads the usage of Claude and Codex through each account's own CLI, without reading a token or sending a message. It built the `/usage` window; this story can use the same reading.
- For the builder: today's page checks the sign-in again each time AgentPier becomes active. Usage needs reading only on opening Settings and on Refresh.
