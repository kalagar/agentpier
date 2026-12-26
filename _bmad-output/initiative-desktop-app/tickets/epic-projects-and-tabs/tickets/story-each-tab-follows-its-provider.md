---
id: 6
type: story
title: "Each tab follows its provider"
parent: epic-projects-and-tabs
covers: ["E01-REQ-35", "E01-REQ-36", "E01-REQ-37", "E01-REQ-38"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-4", "INV-5", "INV-6", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/epic-projects-and-tabs.md"]
after: [5]
refined: true
hitl: true
risk: medium
---

# Each tab follows its provider

## Description

Mansour sees at a glance whether a tab belongs to Claude, Codex or Copilot. Each provider has one logo and one colour, and the window takes the look of the tab in front.

- **Colours:** Claude is orange, Codex green, Copilot purple, as in the approved Figma frames.
- **Where:** tab dot, tint and underline of the selected tab, logo, soft glow, border of the message box, effort, send, and the "+" of "New chat". Everything else stays neutral.
- **Changing it:** choosing another account before the first message changes the look of that tab at once. The text stays, and nothing is sent.
- **Models do not matter:** a Copilot tab stays purple, also with a model that Codex offers.
- **Two accounts of one provider** have the same colour. Their names tell them apart. Today each account has its own colour.
- **Copilot is a preview** until "Work with Copilot in a tab" connects it: Mansour can choose it and see its look, but not send.
- **Terminal tabs** have no provider and stay neutral.

## Requirements

- **E01-REQ-35 — Provider identity:** AgentPier shall pair each provider logo with its accent from one shared mapping (Claude #E88952, Codex #10B981, GitHub Copilot #9B7BFF).
- **E01-REQ-36 — Selection:** WHEN the selected provider changes before sending, AgentPier shall update only that tab immediately without clearing its draft or sending a message.
- **E01-REQ-37 — Tab identity:** WHEN switching or restoring tabs, AgentPier shall show the theme of each tab’s own provider, independent of model name.
- **E01-REQ-38 — Accent scope:** AgentPier shall apply the accent to the tab dot, active tint and underline, center logo, soft glow, composer border, effort and send controls while keeping neutral surfaces and status colors.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-4` (Close is safe), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: colours, icons and accounts in the cmux toolbar, and the accounts file.
- Must not change: the colours and icons of tab states, warnings and errors.
- Must not change: the layout from "New chat matches the approved layout".
- The launcher window shows the same provider colours, but no Copilot.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E01-REQ-35 | Ask the app for the logo and colour of every configured account and of Copilot | Claude accounts give the Claude logo and #E88952, Codex accounts #10B981, Copilot #9B7BFF | Self-check |
| E01-REQ-35, own colours | An accounts file with other colours for each account | The app still uses the three provider colours | Self-check |
| E01-REQ-35, everywhere | Open the account menu, a chat, an approval card and the settings window | Each account has its provider's logo and colour in all of them | By hand in the app |
| E01-REQ-35, two accounts | Open a tab for each of the two Claude accounts | Both have the same colour; the tab and the message box tell them apart by name | By hand in the app |
| E01-REQ-36 | Type text in a new Claude chat, then choose a Codex account | Logo, colours, model and effort change at once; the text and the cursor stay | By hand in the app |
| E01-REQ-36, keyboard | Do the same with ⌘1 to ⌘4, several times in quick succession | The tab ends with the look of the last chosen account, and the text stays | By hand in the app |
| E01-REQ-36, other tabs | Have a Claude, a Codex and an unstarted tab open; change the account of the unstarted one | The other two keep their colour, choices and text | By hand in the app |
| E01-REQ-36, nothing sent | Change the account five times, then look at the tab and the agents' conversations | No message, no new conversation and no running agent | By hand in the app |
| E01-REQ-37, switching | Change between a Claude, a Codex and a terminal tab, then between two projects | The window shows the colour of the tab in front; the terminal tab is neutral | By hand in the app |
| E01-REQ-37, hidden tab | A Claude agent finishes in the background while a Codex tab is in front | The Codex tab keeps its colour; the Claude tab keeps its orange dot | By hand in the app |
| E01-REQ-37, model name | Choose every offered model in a Claude and in a Codex tab | The colour never changes with the model | By hand in the app |
| E01-REQ-37, shared model | Copilot with a model that Codex offers too | The logo and colour are Copilot's | Self-check |
| E01-REQ-37, restart | Quit with a Claude, a Codex and an unstarted tab that was changed to Codex, then reopen | Each tab has its colour, choices and text back, and nothing runs | By hand in the app |
| E01-REQ-37, removed account | Reopen a tab whose account is no longer configured | It keeps the look of its provider and names the missing account, as before | Self-check |
| E01-REQ-38, Claude | Compare a new Claude chat at 1280 × 1024 with its frame | Tab dot, tint, underline, logo, glow, box border, effort, send and the "+" of "New chat" are orange; everything else is neutral | By hand in the app |
| E01-REQ-38, Codex | The same with a Codex account and its frame | The same parts are green | By hand in the app |
| E01-REQ-38, Copilot | The same with the Copilot preview and its frame | The same parts are purple | By hand in the app |
| E01-REQ-38, tabs not in front | Look at tabs that are not selected | Only their dot has a colour; they have no tint and no underline | By hand in the app |
| E01-REQ-38, states | Show "Needs you", "Finished" and "Stopped" in a Claude and a Codex tab | The states keep their own colours, icons and words; "Finished" is not mistaken for the green of Codex | By hand in the app |
| E01-REQ-38, running chat | Send a message in a Codex tab, open an approval card in a Claude tab | Stop, send and the card's main button have the provider's colour; the text of answers stays neutral | By hand in the app |
| E01-REQ-38, cannot send | Look at the send button of an empty new chat, then type a letter | It is neutral first, then in the provider's colour | By hand in the app |
| E01-REQ-38, readable | Measure the contrast of the send arrow on each colour, and of the effort text on its background | At least 4.5 to 1 for all three | Self-check |
| E01-REQ-38, movement | Change the account with Reduce Motion on in the Mac's settings | The colours change without an animation | By hand in the app |
| Copilot preview | Open the account menu in the workspace and choose Copilot | It is marked "Preview". The tab takes the Copilot look, sending is disabled, and the reason is "Copilot is not connected yet" | By hand in the app |
| Copilot preview, back | Type text in the preview, then choose a Claude account and send | The chat starts with the typed text | By hand in the app |
| Copilot preview, restart | Quit with a Copilot preview tab that holds text, then reopen | The tab and its text are back, and still nothing can be sent | By hand in the app |
| INV-1 | Type a made-up word, change the account, quit, then search `preferences.json` in `~/.config/session-composer/` for it | No match | By hand |
| INV-6 | Change a tab from Claude to the second Codex account and ask for `$CODEX_HOME` and the folder | Both belong to that account and project | By hand in the app |
| INV-7 | Reopen the app with tabs of both providers and wait one minute | No agent starts | By hand |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent codex` | The installer finishes and writes the same cmux colours and icons as before. The launcher window opens with Codex chosen and offers no Copilot | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added. Mansour does the comparison with the frames.

Verify: Change Claude to Codex before sending, with text in the box and other tabs open. Change models, switch projects, and reopen the app. Compare all three looks with Figma.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/epic-projects-and-tabs.md, section Requirements
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=25-1724 (03a New Session / Claude)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=25-1780 (Codex New Session)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=25-1836 (03c New Session / Copilot)
- related — _bmad-output/initiative-desktop-app/tickets/epic-copilot-accounts/epic-copilot-accounts.md

## Notes

- Decision: 2026-12-26 — The provider's colour replaces the account's own colour everywhere in the app. The cmux toolbar keeps the account colours, because it shows accounts and not tabs.
- Decision: 2026-12-26 — The Copilot preview is in the workspace's account menu, marked "Preview", and cannot send.
- Decision: 2026-12-26 — The window takes the neutral look when a terminal tab or no tab is in front. The frames draw no such case.
- Checked in the code: today the colour comes from the account (`AgentID.accent`), first from the accounts file. Claude 10X is purple (#CBA6F7), close to the new Copilot purple.
- Checked: a model never changes the account of a tab, because the model menu lists only the models of the chosen account.
- Checked: the dark send arrow on the new colours has a contrast of 7.2 (Claude), 7.3 (Codex) and 5.9 (Copilot) to 1.
- For the builder: an account that is neither Claude nor Codex is treated as Codex or Claude in several places today. The preview must not reach any code that starts an agent.
