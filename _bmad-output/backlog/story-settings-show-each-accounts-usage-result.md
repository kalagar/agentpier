---
title: "Settings show each account's usage"
ticket: 1
status: done
interactive: true
review: "medium"
baseline_revision: "0bb9c1a483bd8882be32155967ff05db17b808a4"
---

# Settings show each account's usage: result

Each signed-in account in Settings shows its plan limits as bars below its name. The rest of the page stays as in frame 08d.

"Rendered" means the real Settings view in a window of a throwaway copy of the app, with its own home folder and stub agents in place of `claude` and `codex`, saved as images. macOS did not allow clicks or screenshots of the running app. No real account was used. "Self-check" means `AgentPier --self-check`: passed on the committed code. The images were made before the two review fixes, which do not change the view.

## Verification & AC Proof

Paths are below `composer/Sources/AgentPier/` unless they start at the root.

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| REQ-01 | `Workspace/SettingsView.swift:60`, `:87` | Rendered; self-check | Both Claude accounts show their own usage. Codex with values in Settings: NOT VERIFIED; its reply is parsed in the self-check |
| REQ-02 | `Workspace/UsageView.swift:250` | Rendered, two and three limits | Each limit of the stub, with its percentage. Compared with a real CLI: NOT VERIFIED |
| REQ-03 | `Workspace/UsageView.swift:305` | Rendered | "Resets today at 5:14", "Resets Thu at 2:14". Compared with a real CLI: NOT VERIFIED |
| REQ-04 | `Workspace/SettingsView.swift:22` | Self-check of the model | Every signed-in account is read again, also when another check takes over. A click on the button: NOT VERIFIED |
| REQ-05 | `Workspace/UsageView.swift:259` | Rendered with failing stubs; self-check | "Usage is not available right now."; no old value stays. Without a real network: NOT VERIFIED |
| REQ-06 | `Workspace/AuthStatus.swift:133` | Self-check | A signed-out account has no usage. The row itself was not rendered: NOT VERIFIED |
| REQ-07 | `Workspace/UsageView.swift:250` | Rendered, compared with frame 08a by the builder | Bars, track, amber warning and triangle match. The reset text differs, see Rulings |
| REQ-07, unchanged page | `Workspace/SettingsView.swift` | Rendered at 760 and 520 points, and at 200% zoom | Title line, colour button, state and buttons as before; nothing is cut off. Choosing a colour: NOT VERIFIED |
| REQ-08 | `Workspace/UsageView.swift:257` | Rendered | "Reading usage…", then the usage |
| INV-2 | none | Reading the code | No token, Keychain item or `.claude.json` is opened; the CLIs are asked |
| INV-3 | none | Reading the code | Nothing is written. Comparing the real settings files: NOT VERIFIED |
| INV-5 | none | `./install.sh --yes --home "$(mktemp -d)"`, before the review fixes | Exit 0. Opening the launcher: NOT VERIFIED |
| INV-6 | `Workspace/AuthStatus.swift:130` | Rendered with different values per config folder; self-check | Neither account shows the other's values |

## Acceptance

Mansour checked the installed app with the real accounts on 2026-12-28: "it works". Which of the rows marked NOT VERIFIED this covers was not recorded.

## Rulings

- Ruling: the reset text is the one of the `/usage` window, "Resets Thu at 2:14", not "Resets Tuesday" - the ticket asks for the reset time, which the frame leaves out - one line to change.
- Ruling: a nearly used-up limit is amber, as in frame 08a, also where the `/usage` window shows red - the ticket names 08a - one line to change.
- Ruling: more than two limits go to a second line, and one column is used where two would cut the texts - the frame shows only two limits - none known.
- Ruling: the Settings window opens 90 points higher - otherwise three accounts with usage need scrolling - one number to change.

## Known limits

- After a switch to another Codex person outside AgentPier while Settings is open, the old usage stays until Refresh. Codex reports only "ChatGPT", not who is signed in.

## Review

Medium, one independent reviewer, who read the code only. No high or medium findings, two low ones, both confirmed. The fixes were tested, but not reviewed again.

- Fixed, low: ⌘, with Settings already open brought old usage to the front. It is now read again. The key press itself: NOT VERIFIED.
- Accepted, low: the Codex switch under Known limits. The code comment now says so.
