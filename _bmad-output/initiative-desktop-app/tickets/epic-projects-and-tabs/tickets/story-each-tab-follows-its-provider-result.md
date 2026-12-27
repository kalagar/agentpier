---
title: "Each tab follows its provider"
ticket: 6
status: done
interactive: true
review: "medium"
baseline_revision: "f7b6b3ebcd61b08b2ba9e922bbf4131de737be25"
---

# Each tab follows its provider: result

## How it was checked

"Self-check" is `cd composer && swift run AgentPier --self-check`; the cases are in `Workspace/SelfCheck.swift` (`checkProviders`). "Live" is a scratch copy of the app with its own home folder. A hook in that copy, which is not in the repository, sent keys and took screenshots. Chats with cards and states used a stub agent. Source paths are relative to `composer/Sources/AgentPier/`.

## Verification & AC Proof

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| E01-REQ-35 | `Agents/Agent.swift:7` | Self-check | Claude #E88952, Codex #10B981, Copilot #9B7BFF, each with its logo |
| E01-REQ-35, own colours | `Agents/Agent.swift:7` | Self-check, accounts with other colours | The provider colours win |
| E01-REQ-35, everywhere | `Pickers/AgentPicker.swift:16`, `Workspace/SettingsView.swift:23` | Live | Account menu and Settings show logo and colour. A chat and its card show the colour, not a logo (see Rulings) |
| E01-REQ-35, two accounts | same | Self-check; live, one tab changed between both | Same colour, different names. Two such tabs side by side: NOT VERIFIED |
| E01-REQ-36 | `Composer/ComposerModel.swift:215` | Live: text, cursor after 4 letters, ⌘3 | Look and choices change at once; text and cursor stay |
| E01-REQ-36, keyboard | same | Live: ⌘1, ⌘2, ⌘3, ⌘1, ⌘2 at once | Ends on the second account with the text. ⌘4 needs a fourth account: NOT VERIFIED |
| E01-REQ-36, other tabs | same | Self-check, three tabs | The other two keep account, model and text |
| E01-REQ-36, nothing sent | same | Self-check, five changes | No tab started or works |
| E01-REQ-37, switching | `Workspace/WorkspaceView.swift:66`, `:178` | Live: Claude, Codex, terminal | Window follows the tab; the terminal is neutral. Two projects: NOT VERIFIED |
| E01-REQ-37, hidden tab | same | Live, stub: a Codex turn ends behind a Claude tab | Both keep their colours. The case as written, with Claude behind Codex: NOT VERIFIED |
| E01-REQ-37, model name | `Agents/Agent.swift:7` | None; colour is read only from the provider | Choosing every model by hand: NOT VERIFIED |
| E01-REQ-37, shared model | same | Self-check, Copilot with "gpt-5" | Copilot's logo and colour |
| E01-REQ-37, restart | `Composer/ComposerModel.swift:63` | Live, quit and reopened | Copilot, Codex and terminal tabs return with texts; nothing works. A Claude tab: NOT VERIFIED |
| E01-REQ-37, removed account | `Agents/Agent.swift:7` | Self-check | Keeps the Codex look and names the account |
| E01-REQ-38, Claude | `Composer/ComposerView.swift:122`, `:220` | Live at 1280 × 1024, compared with node 25:1724 | The listed parts are orange. Mansour's comparison: NOT VERIFIED |
| E01-REQ-38, Codex | same | Live, node 25:1780 | The same parts are green. Mansour's comparison: NOT VERIFIED |
| E01-REQ-38, Copilot | same | Live, node 25:1836 | The same parts are purple; send is neutral, because it is disabled. Mansour's comparison: NOT VERIFIED |
| E01-REQ-38, tabs not in front | `Workspace/WorkspaceView.swift:269` | Live | Only the dot has a colour |
| E01-REQ-38, states | no change | Live, stub | "Needs you" and "Finished" keep their colours, icons and words. "Stopped": NOT VERIFIED |
| E01-REQ-38, running chat | `Workspace/ChatView.swift:193`, `:206` | Live, stub | Send, card and its main button have the colour; answers are neutral. Stop button and a real agent: NOT VERIFIED |
| E01-REQ-38, cannot send | `Composer/ComposerView.swift:304` | Live | Neutral when empty, in colour after typing |
| E01-REQ-38, readable | `DesignSystem/Theme.swift:44` | Self-check | At least 4.5 to 1 for all three |
| E01-REQ-38, movement | uses the existing motion helpers | None | NOT VERIFIED |
| Copilot preview | `Agents/Agent.swift:82`, `Composer/ComposerModel.swift:138`, `Providers/CopilotProvider.swift` | Self-check; live, chosen from the menu, then ⌘↩ | Marked "Preview"; "Copilot is not connected yet"; nothing starts |
| Copilot preview, back | same | Self-check | With a Claude account the text stays and sending is allowed. Sending it: NOT VERIFIED |
| Copilot preview, restart | `Composer/ComposerModel.swift:63` | Self-check; live | Tab, text, "Auto" and "High effort" return; it cannot send |
| INV-1 | no change | Live, made-up word searched in `preferences.json` | No match |
| INV-4 | `Workspace/SessionStore.swift:59` | Live restart | 3 tabs restored, 0 failed. Forced quit: NOT VERIFIED |
| INV-5 | no change outside `composer/` | `./install.sh --yes --home "$(mktemp -d)"`; `./composer/scripts/build.sh --no-install`; launcher with `--agent codex` in the scratch copy | Exit 0 twice; account colours for cmux unchanged. The launcher opens with Codex and offers no Copilot. The launcher from the bundle: NOT VERIFIED |
| INV-6 | no change | None | NOT VERIFIED with a live agent |
| INV-7 | no change | Live restart, a few seconds | Nothing works. One minute: NOT VERIFIED |
| OKR-1 | none | Daily tally by Mansour | NOT VERIFIED |

2026-12-27: Mansour tested the installed build by hand, reported that it all works, and had the story marked done. The rows above keep what this build itself verified.

## Rulings

- Ruling: the send button of an empty new chat is neutral - the ticket asks for it, but the frames show it in colour - one condition to remove.
- Ruling: the effort background has 9% of the accent, the frames have 12% - with 12%, Copilot's text is calculated at about 4.4 to 1, below the required 4.5 - one number in `Theme.Tint`.
- Ruling: chats and approval cards show the provider's colour without a logo - they had none, and the ticket forbids layout changes - add the logo to both.
- Ruling: the Codex logo is now the one from Figma - the app had an older one - swap one drawing back.
- Ruling: the dot of a stopped tab stays grey - the ticket keeps the colours of tab states - one condition to remove.
- Ruling: the preview offers only "Auto" and shows "High effort", as in the frame - no real Copilot list exists yet - replaced when Copilot is connected.
- Ruling: Copilot accounts in the accounts file are ignored - they cannot run yet - remove one filter when they can.

## Review

Level: medium, one independent reviewer, two passes. Verdict: one medium finding, fixed. All assigned files were covered. No finding was rejected.

- Fixed: a restored Copilot tab showed "auto" and "Default effort", and its menus kept loading. A new self-check case fails without the fix and passes with it.
