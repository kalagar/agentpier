---
title: "Add an account in Settings"
ticket: "story-add-an-account-in-settings"
status: done
interactive: true
review: "medium"
baseline_revision: "0de2afcb1e82a5c25fb39768a5d7c1e0febff04b"
---

## Verification & AC Proof

Run after the last edit: `swift build` (no warnings), `swift run AgentPier --self-check` (passed),
`./install.sh --yes --home "$(mktemp -d)"` (exit 0). The sheet and Settings were rendered to images
and compared with Figma frame 08b. The app was not clicked through: macOS refused keystrokes.

| ID | Implementation | Executed test | Observed result |
|---|---|---|---|
| REQ-01 | `SettingsView.swift`, "Add Account" button | Rendered Settings | Button shows |
| REQ-02 | `AddAccountSheet.swift`, provider choice | Rendered sheet | Claude and Codex, not Copilot |
| REQ-03 | `Agent.swift`, `proposal` | Self-check `checkAddedAccount` | Taken and existing folders are skipped |
| REQ-04 | `SettingsView.swift`, sheet `onAdded` | NOT VERIFIED (real sign-in) | - |
| REQ-05 | `Agent.swift`, `add` | Self-check | Account is in `AgentID.allCases`; menu NOT VERIFIED |
| REQ-06 | `Agent.swift`, `add` writes `accounts.json` | Self-check reads the file | Entry saved; app restart NOT VERIFIED |
| REQ-07 | `AddAccountSheet.swift`, `problem` | NOT VERIFIED | - |
| INV-2 | No login or token is read | Code review | Sign-in runs through the CLI |
| INV-3 | Only `accounts.json` is written | Code review | No agent settings file is written |
| INV-5 | `accounts.json` format | Sandbox install twice with an added account | Toolbar icon and actions generated |
| INV-6 | `proposal` | Self-check | Own id and folder |

## Review

Medium, one fresh reviewer. Three findings, all fixed: an existing folder could be taken over;
the file and the running list could differ; a new `accounts.json` lost the toolbar fields.

## Rulings

- Ruling: the folder is shown, not typed - it cannot collide - a user cannot pick an existing folder.
- Ruling: no cmux icon at add time - no requirement asks for it - it appears after `./install.sh`.
- Known limit: `./install.sh --reconfigure` rebuilds the list and drops accounts added in the app.

Marked done by Mansour, 2026-12-31. The rows above that say NOT VERIFIED were not re-run.
