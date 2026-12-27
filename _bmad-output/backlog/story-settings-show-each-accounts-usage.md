---
id: 1
type: story
title: "Settings show each account's usage"
invariants: ["INV-2", "INV-3", "INV-5", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: false
hitl: false
risk: low
---

# Settings show each account's usage

## Description

Mansour opens Settings and sees how much of its limits each account has used. The page itself also gets better than today's plain account list.

- **Usage:** each signed-in account shows its limits, the part used and when each limit resets.
- **Page:** the settings page follows the approved Figma frame "08 Accounts Settings".
- **When:** this is for the future. It is not part of the current build order.

## Requirements

- **REQ-01 — Usage per account:** WHEN Mansour opens Settings, AgentPier shall show the usage of each signed-in account.
- **REQ-02 — Limits:** AgentPier shall show the percentage used of each limit the provider reports for the account.
- **REQ-03 — Reset:** AgentPier shall show the reset time of each limit for which the provider reports one.
- **REQ-04 — Refresh:** WHEN Mansour clicks Refresh, AgentPier shall read the usage of each signed-in account again.
- **REQ-05 — Usage unavailable:** IF the usage of an account cannot be read, THEN AgentPier shall say so on that account.
- **REQ-06 — Signed out:** WHILE an account is signed out, AgentPier shall show no usage for it.
- **REQ-07 — Approved page:** The settings page shall match the Figma frame "08 Accounts Settings".

## Invariants & Boundaries

- Binding invariants: `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder)
- Must not change: zoom in the settings window.
- Out: repairing sign-in and sign-out; owner: "Sign-in and sign-out in Settings do not work as expected".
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
| REQ-07 | Compare the page with the frame | Rows, texts, buttons and the note about passwords match | By hand in the app |
| INV-2 | Read the code that gets the usage | It opens no token, Keychain item or `.claude.json` | Code read |
| INV-3 | Compare the agents' settings files before and after opening Settings and clicking Refresh | Unchanged | By hand |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`, then open the launcher | Both work | By hand |
| INV-6 | Compare two accounts of one provider with different usage | Neither shows the other's values | By hand in the app |

Verify: Open Settings and compare the usage of every account with what its own CLI reports.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-2605 (08 Accounts Settings)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=35-1997 (08a Accounts Settings / Usage: frame 08 with usage in each account's row)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag (AgentPier Component Specimen 2, the usage cards at the bottom)

## Notes

- Source: Mansour, by voice, 2026-12-27: the settings page should be enhanced and improved, and must show the usage of each account.
- Decision: 2026-12-27 — This is a ticket for the future.
- Assumption: "Enhanced and improved" means the approved frame 08 plus usage. Mansour named no other improvement.
- Assumption: "Usage" means the plan limits on the Figma card: 5-hour limit and weekly limit, each with percentage used and reset. Not tokens or cost.
- Answered in Figma, 2026-12-27: usage goes in each account's row, and an account without usage says "Usage is not available right now." (frame 08a).
- Open question: How does "loading" look? Figma does not show it. Owner: Mansour, in Figma.
- Open question: How can AgentPier read a Claude account's usage without its token (INV-2) and without sending a message? Not investigated.
- Checked, not tried: the protocol of codex-cli 0.180.0 has the request `account/rateLimits/read`. It returns percentage used, length and reset time per limit.
