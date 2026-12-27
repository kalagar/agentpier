---
id: 3
type: story
title: "Add an account in Settings"
invariants: ["INV-2", "INV-3", "INV-5", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md", "_bmad-output/initiative-desktop-app/tickets/epic-copilot-accounts/epic-copilot-accounts.md"]
after: []
refined: false
hitl: false
risk: medium
---

# Add an account in Settings

## Description

Mansour adds a new account in Settings and signs in to it there. Today Settings only lists the accounts that exist; a new one needs the installer, `./install.sh --reconfigure`.

- **Providers:** Claude and Codex. Copilot joins once AgentPier can run Copilot accounts.
- **When:** this is for the future. It is not part of the current build order.

## Requirements

- **REQ-01 — Add:** AgentPier shall offer adding an account in Settings.
- **REQ-02 — Provider:** WHEN Mansour adds an account, AgentPier shall offer each provider whose accounts it can run.
- **REQ-03 — Own home:** AgentPier shall give each added account a config folder that no other account uses.
- **REQ-04 — Sign in:** WHEN an account is added, AgentPier shall offer to sign it in through its CLI.
- **REQ-05 — Usable:** WHEN an account is added, AgentPier shall list it in the account menu of a new session.
- **REQ-06 — Kept:** WHEN AgentPier opens again, AgentPier shall still list the added account.
- **REQ-07 — CLI missing:** IF the CLI of the chosen provider is not installed, THEN AgentPier shall say so.

## Invariants & Boundaries

- Binding invariants: `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder)
- Must not change: existing accounts, their folders and their sign-ins.
- Out: running Copilot; owner: "Work with Copilot in a tab" in epic-copilot-accounts.
- Out: renaming and removing accounts. Mansour did not ask for it.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01, REQ-04 | Add a second Codex account in Settings and sign in | It is listed as signed in | By hand in the app |
| REQ-02 | Look at the offered providers in a version that cannot run Copilot | Claude and Codex, not Copilot | By hand in the app |
| REQ-03, INV-6 | Ask for `$CODEX_HOME` in a tab of each Codex account | Two different folders | By hand in the app |
| REQ-05 | Open the account menu of a new session | The new account can be chosen | By hand in the app |
| REQ-06 | Quit and open AgentPier | The new account is still there | By hand in the app |
| REQ-07 | Add an account of a provider whose CLI cannot be found | A message names the missing CLI | By hand in the app |
| INV-2, INV-3 | Compare the existing accounts' settings files and sign-in states before and after | Unchanged | By hand |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`, then open the launcher | Both work | By hand |

Verify: Add a second Codex account in Settings, sign in, restart AgentPier, and chat with it beside the first one.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- related — _bmad-output/initiative-desktop-app/tickets/epic-copilot-accounts/epic-copilot-accounts.md, section Requirements (E06-REQ-02)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-2605 (08 Accounts Settings)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=35-1724 (08b Accounts Settings / Add Account)

## Notes

- Source: Mansour, by voice, 2026-12-27: "I don't have option to add a new account", with GitHub Copilot as the example.
- Assumption: This is for the future, like the other two tickets of the same day.
- Answered in Figma, 2026-12-27: an "Add Account" button opens a sheet with provider, name, optional description and folder (frame 08b).
- Open question: Does an account added here also get a cmux toolbar icon? Today only the installer creates these.
- Open question: Should Copilot accounts be added here too, instead of only in the installer (E06-REQ-02)? Owner: Mansour, before "Work with Copilot in a tab" starts.
- Checked: the installer allows at most 2 Claude and 2 Codex accounts; the app reads at most 9 from `~/.config/cmux-kit/accounts.json`, once per launch. This Mac has no such file, so the app shows its three built-in accounts.
