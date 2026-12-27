---
title: "Sign-in and sign-out in Settings do not work as expected"
ticket: 2
status: done
interactive: true
review: "medium"
baseline_revision: "b5b092596bddffa34aec00460cb9def3b69f23bb"
---

# Sign-in and sign-out in Settings do not work as expected: result

Settings checks the accounts again when a sign-in ends. "Sign In" can be used again after a failed login. A failed sign-out shows its reason.

No real account was signed in or out. "Driver" means a temporary start option, removed again, that opened the app's real Settings and sign-in windows in a test home with stubs for `claude` and `codex`. "Self-check" means `AgentPier --self-check`.

## Causes

1. **Sign-in, old state:** nothing checked the account after the login command ended. Seen with the driver on the old code: the login ended, its window closed, and no status command followed.
2. **Sign-in, no second try:** after a failed login, "Sign In" only showed the old window again. No login command ran until that window was closed. Found by the reviewer in the code; not run on the old code.
3. **Sign-out, no error:** the result of the logout command was thrown away.
4. **Sign-out, old answer:** a check that began before the sign-out could put "Signed in" back.

It is not known which of these Mansour saw. A missing `claude` or `codex` in the sign-in window was ruled out on this Mac.

## Verification & AC Proof

Paths are below `composer/Sources/AgentPier/Workspace/`.

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| BUG-01 | `AuthStatus.swift:15` | Self-check with a stub of Claude | The logout command runs for that account. Real accounts, and Codex sign-out: NOT VERIFIED |
| BUG-02 | `AuthStatus.swift:84` | Self-check, with a slow older check running | "Signed out" shows and stays |
| BUG-03 | `WorkspaceController.swift:468` | Driver: first login fails, then "Sign In" again | The second login command ran and the account was signed in. Real login: NOT VERIFIED |
| BUG-04 | `WorkspaceController.swift:491`, `:523` | Driver | The status command ran as soon as the login ended; the model said signed in |
| BUG-05, sign-out | `AuthStatus.swift:84`, `SettingsView.swift:53` | Driver; self-check: error text, no text, and an account that stays signed in | The alert opened with "Could not sign out of Claude Personal" and the reason of the stub. Its look on the screen: NOT VERIFIED |
| BUG-05, sign-in | `WorkspaceController.swift:491` | Driver | The sign-in window stays open with the command's message |
| BUG-06 | `AuthStatus.swift:84` | Self-check with two accounts | The other account stays signed in |
| BUG-07 | none | Driver on the old code | Does not apply: the old code was wrong |
| INV-2 | none | Reading the code | No token, Keychain item or `.claude.json` is opened |
| INV-3 | none | Reading the code | No agent settings file is written |
| INV-6 | none | Reading the code | Account and config home are chosen as before |

### Self-check

The full self-check stops in `checkRecall` (arrow keys in the message box), so it does not pass. The old code stops at the same place. Behind it, `checkMarkdownViews` and `checkToolViews` fail on the old code too, with the same lines. With these three left out in a temporary copy, all other checks pass with this change. The new sign-out check fails when the rule "only the newest answer counts" is removed.

Later on 2026-12-27, this branch (cb49054) was merged with the open PR #21 (e9c4787) in a temporary copy. There the full self-check passes, with nothing left out.

## Rulings

- Ruling: a failed sign-out uses the system's alert - Figma's frame 08 has no such state, and AgentPier uses this alert elsewhere - replace it when the state is designed.

## Known limits

- If two sign-outs run at once and both fail, only the last reason shows. Both rows are still correct.
- If a logout command removes the login but ends with an error, the alert shows although the row says "Signed out".

## Review

Medium, one independent reviewer. Three findings.

- Fixed, medium: "Sign In" did not try again after a failed login.
- Fixed, low: closing the sign-in window by hand skipped the new check of the accounts.
- Not fixed, low: two failed sign-outs at once, see Known limits.

The fixes were tested with the driver, but not reviewed again. The driver did not close the sign-in window by hand.
