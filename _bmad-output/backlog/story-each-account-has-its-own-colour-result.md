---
title: "Each account has its own colour"
ticket: 11
status: done
interactive: true
review: "medium"
baseline_revision: "6b79cd8bee5eb5504a50c2f02119ce68c1b35317"
---

# Each account has its own colour: result

Each account has its own colour everywhere in the app, and Settings has a menu of seven colours per account. The built-in Claude accounts are named "Claude Personal" and "Claude Work".

"Live" means the scratch app with its own home folder and stub agents in place of `claude` and `codex`. No real account was used. "Self-check" means `AgentPier --self-check`: passed on the final code. After the live checks, the review fixes changed the starting colour of removed accounts, the Settings layout and the scrolling of the menu. Only Settings was then checked live again.

## Verification & AC Proof

Paths are below `composer/Sources/AgentPier/` unless they start at the root.

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| REQ-01 | `Agents/Agent.swift:57` | Live, no accounts file; self-check | The menu shows "Claude Personal" and "Claude Work" |
| REQ-01, own names | `Agents/Agent.swift:57` | Self-check; live with a file that says "Claude 5X" | The name from the file |
| REQ-02 | `config/presets.json` (root) | `./install.sh --yes --home "$(mktemp -d)"` | Exit 0; the accounts file has the new names |
| REQ-03 | `Agents/AccountColour.swift:30` | Self-check: two Claude, two Codex, Copilot preview | Five different colours |
| REQ-04 | `Agents/Agent.swift:126` | Live | The Claude logo twice, in two colours, in the menu and in Settings |
| REQ-05 | `Agents/Agent.swift:129` | Live, new tab of each Claude account, a running chat and the launcher | Dot, tint, underline, logo, glow, border, effort and send have the account's colour |
| REQ-05, lists | `Agents/Agent.swift:129` | Live | Past conversations and ⌘K search of both Claude accounts, approval card of Claude Work: the account's colour. Approval cards of Claude Personal and Codex, past conversations of Codex: NOT VERIFIED |
| REQ-06 | `Workspace/SettingsView.swift:123` | Live, mouse | Seven colours for each listed account |
| REQ-06, design | `Workspace/SettingsView.swift:179` | Live, compared with frame 08d by the builder | Button, menu, order and checkmark match. Mansour compared it on 2026-12-27: it matches (reported by the product owner session) |
| REQ-06, keyboard | `Workspace/SettingsView.swift:223` | Live: Tab, arrow keys, Return, Escape | A colour can be chosen without the mouse |
| REQ-07 | `Agents/AccountColour.swift:76` | Live, with a chat of that account running | Tab, card, "New chat" and past chats change at once; other accounts keep theirs |
| REQ-08 | `Preferences/PreferencesStore.swift:153` | Live, stopped and started again | The chosen colour is still there. The app was ended with `kill`, not with Quit |
| REQ-09 | `DesignSystem/Theme.swift:40` | Self-check, all seven colours | At least 4.5 to 1 |
| REQ-10 | `DesignSystem/Theme.swift:40` | Self-check, all seven colours | At least 4.5 to 1 |
| REQ-11 | `Workspace/SettingsView.swift:147`, `:214` | Accessibility names of the button and the colours read in the running app | "Colour of Claude Work", and each colour's name. Listening with VoiceOver, including the chosen state: NOT VERIFIED |
| REQ-12 | `Preferences/PreferencesStore.swift:69` | Self-check; live with a saved "teal" | The starting colour; the other choices stay |
| REQ-13 | `Agents/AccountColour.swift:5` | Self-check | The names and values of the requirement |
| REQ-14 | `Agents/AccountColour.swift:24` | Self-check | The starting colours of the requirement, also for a removed account |
| REQ-15 | `Agents/AccountColour.swift:76` | Self-check; live | Both Claude accounts in Orange, no warning |
| INV-2 | none | Reading the code | No login, token, Keychain item or `.claude.json` is touched |
| INV-3 | `Preferences/PreferencesStore.swift:153` | Checksums of the scratch home's Claude and Codex settings | Unchanged. The choice is in AgentPier's own `preferences.json` |
| INV-5 | none | Live, started with `--agent claude-work`, then each account chosen | It opens, with the new names and colours. Started from cmux: NOT VERIFIED |
| INV-6 | none | Live, Claude Work after its colour was changed; the stub reports `CLAUDE_CONFIG_DIR` | The work folder. With the real agent: NOT VERIFIED |

## Rulings

- Ruling: the whole Settings window follows frame 08d, so its title is "Accounts" - the frame decides the look - the title is one line to change.
- Ruling: the signed-in address stays, beside the account's description - the frame does not show it, but it tells who is signed in - remove it if it disturbs.
- Ruling: accounts with other ids get the next free colour, Copilot's purple last - the ticket names only the installer's accounts - from the eighth account on, colours repeat.
- Ruling: the status line's names without an accounts file are "Personal" and "Work" too - they repeat the built-in names - none known.

## Known limits

- An existing `~/.config/cmux-kit/accounts.json` keeps its names. Where it says "Claude 5X", the app shows that until `./install.sh --reconfigure`.
- `docs/screenshots/` still shows the old names and colours.

## Review

Medium, one independent reviewer. Four findings; all were confirmed and fixed. The fixes were tested, but not reviewed again.

- Fixed, medium to low: a removed "Claude Work" or "Codex Work" took the colour of the first account of its provider.
- Fixed, low: "Sign Out" was cut in a small Settings window at high zoom.
- Fixed, low: the arrow keys could reach a colour outside the visible part of the menu.
- Fixed, low: the status line still said "5X" and "10X" without an accounts file.
