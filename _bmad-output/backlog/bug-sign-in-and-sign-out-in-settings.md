---
id: 2
type: bug
title: "Sign-in and sign-out in Settings do not work as expected"
covers: []
invariants: ["INV-2", "INV-3", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: false
hitl: true
risk: medium
severity: P2
---

# Sign-in and sign-out in Settings do not work as expected

## Description

Mansour reports that signing out of an account and signing in again from Settings does not work as expected. Both must work from Settings, and the page must show the real state afterwards. Mansour does the real sign-ins during the check.

## Reproduction

Not reproduced yet, because a try would sign Mansour out of a real account. Mansour reports that sign-out and sign-in both fail, on all accounts. The last try was a couple of days before 2026-12-27; no error text is known.

On 2026-12-27 Mansour tried Codex again and reported that it seems to work. The Claude accounts are not tried again yet.

Steps to try on the current version, with an account Mansour chooses:

1. Open Settings and click "Sign out" on the account, then confirm.
2. Note what the row shows, and compare it with `claude auth status` or `codex login status` for that account.
3. Click "Sign in" and finish the login in the browser.
4. Note what the sign-in window and the row show, and compare again.

Expected: after step 1 the row says "Signed out"; after step 3 it says "Signed in", without a click on Refresh.

Seen on 2026-12-27 with Claude Code 2.1.358 and codex-cli 0.180.0: the status commands report both Claude accounts and Codex as signed in. `codex logout` in an empty test home answers "Not logged in".

## Cause Hypothesis

From reading the code, none confirmed:

- **Sign-in:** nothing checks the accounts again when the sign-in window closes. The page checks when it opens, on Refresh, and when AgentPier comes to the front. If Mansour returns from the browser before the login command has finished, the row can stay on "Signed out".
- **Sign-out, no error:** the result of the logout command is thrown away. If it fails or takes over 15 seconds, the row goes back to "Signed in" without a reason.
- **Sign-out, old answer:** a check that was already running can finish after the sign-out and put "Signed in" back for a moment.

## Acceptance Criteria

- **BUG-01 — Sign out:** WHEN Mansour confirms "Sign out", AgentPier shall sign that account out through its CLI.
- **BUG-02 — Signed-out state:** WHEN the sign-out has finished, Settings shall show the account as signed out.
- **BUG-03 — Sign in:** WHEN Mansour finishes the login that "Sign in" started, the account shall be signed in for its CLI.
- **BUG-04 — Signed-in state:** WHEN the login command has finished, Settings shall show the account's current state without a click on Refresh.
- **BUG-05 — Failure:** IF a sign-in or sign-out fails, THEN AgentPier shall show the reason.
- **BUG-06 — Only this account:** WHEN Mansour signs one account in or out, AgentPier shall leave the sign-in of every other account unchanged.
- **BUG-07 — No-change proof:** IF the steps above work on the current code, THEN the implementer shall record the proof in the result file.

Verify: Mansour signs one Claude account and one Codex account out and in again from Settings. After each step the row matches the CLI's own status command, and the other accounts stay signed in.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-2605 (08 Accounts Settings)

## Notes

- Source: Mansour, by voice, 2026-12-27: signing out and in from Settings should succeed; "right now, it's not working as expected".
- Assumption: This is for the future too, like "Settings show each account's usage". Mansour called it the "next requirement".
- Assumption: Severity P2, because signing in and out in a terminal is a way around it.
- Answered by Mansour, by voice, 2026-12-27: both sign-out and sign-in, on all accounts, last tried a couple of days ago.
- Open question: Does it still fail for the Claude accounts on the current version, and what does the page or the sign-in window show then? Owner: Mansour, with the steps above.
- Checked in the history: the sign-out code is the same since 2026-12-20. Sign-in moved to its own window on 2026-12-26 (9ab4e84), so the last try may have used the older one.
- For the builder: `AuthStatus.swift` (check and sign-out), `WorkspaceController.signIn` (sign-in window), `SessionLauncher.stageLogin` (login command). There is no test target; add what can be tested to `--self-check`.
