---
id: 2
type: story
title: "Codex asks first"
parent: epic-codex-parity
covers: ["E02-REQ-08", "E02-REQ-09", "E02-REQ-10", "E02-REQ-11", "E02-REQ-12", "E02-REQ-13", "E02-REQ-14", "E02-REQ-15"]
okrs: ["OKR-1"]
invariants: ["INV-2", "INV-3", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-codex-parity/epic-codex-parity.md"]
after: [1]
refined: true
hitl: false
risk: high
---

# Codex asks first

## Description

Codex asks in the chat before it goes beyond the project's limits, and Mansour allows or denies it as in a Claude tab. Today Codex never asks, so such a step just fails.

- **Without asking:** Codex edits files and runs commands inside the project's limits.
- **With asking:** network access, files elsewhere, and other steps beyond those limits. The card shows the full command or the changed file, and Codex's reason.
- **Allow:** counts for this one request.
- **Always Allow:** counts for the identical request until this Codex session ends. AgentPier writes no rule into Codex's settings.
- **Deny:** the step does not run, and Codex goes on without it.
- **Keys:** as in Figma, Return allows and Esc denies. They act on the card only while the message box is empty.
- **Questions:** a question with choices shows the question card. Codex may keep working or end its turn while the question is open; the answer reaches it either way.
- **Not supported:** forms and websites that a connected tool wants to open are refused, and the chat says so.

## Requirements

- **E02-REQ-08 — Edits in the project:** AgentPier shall let Codex edit files in the project folder without asking.
- **E02-REQ-09 — Ask first:** WHEN Codex requests an approval, AgentPier shall show the approval card in its tab.
- **E02-REQ-10 — Wait for an answer:** WHILE an approval is open, AgentPier shall mark the tab as "Needs you".
- **E02-REQ-11 — Pass on the answer:** WHEN Mansour chooses Allow, Always Allow or Deny, AgentPier shall send that choice to Codex.
- **E02-REQ-12 — Always Allow:** WHEN Mansour chooses Always Allow, AgentPier shall limit the approval to the running Codex session.
- **E02-REQ-13 — Questions:** WHEN Codex asks a question with choices, AgentPier shall show the question card in its tab.
- **E02-REQ-14 — Unknown request:** IF Codex sends a request that AgentPier does not support, THEN AgentPier shall refuse it.
- **E02-REQ-15 — Permission note:** AgentPier shall show "Codex can edit files in this project without asking" below the message box of a Codex tab.

## Invariants & Boundaries

- Binding invariants: `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-6` (Right account, right folder)
- Must not change: what Claude asks, and what its three answers do. Its card gets Figma's look and keys too.
- Must not change: Mansour's own Codex hooks and rules still apply before any card.
- IF AgentPier cannot tell what a request is for, THEN it refuses it. It never allows anything by itself.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E02-REQ-08 | Ask Codex to create a file in the project and run the project's tests | Both happen without a question | By hand in the app |
| E02-REQ-09, command | Ask Codex to download a web page with `curl` | The card names Codex and shows the full command and Codex's reason; the page is not downloaded yet | By hand in the app |
| E02-REQ-09, file | Ask Codex to create a file in the home folder with its patch tool | The card shows the path and the change; the file does not exist yet | By hand in the app |
| E02-REQ-09, wider access | Codex asks for more access for the running turn | The card says which folders or network access it wants | Self-check |
| E02-REQ-09, connected tool | A connected tool asks for a yes or no before it acts | The card names the tool and what it wants to do | Self-check |
| E02-REQ-09, look | Compare both cards with Figma, in a Claude tab and a Codex tab | Same layout, account colour, buttons and keys | By hand in the app |
| E02-REQ-09, two at once | Codex sends two requests before the first is answered | One card shows at a time, and each answer goes to its own request | Self-check |
| E02-REQ-09, two tabs | Requests are open in two Codex tabs; answer one | Only that tab goes on; the other card stays | By hand in the app |
| E02-REQ-10 | Leave the tab while a card is open | The tab and its project say "Needs you" until it is answered | By hand in the app |
| E02-REQ-10, withdrawn | Codex withdraws the request, or the turn ends | The card and "Needs you" go away | Self-check |
| E02-REQ-11, Deny | Press Deny on the download | The page is not downloaded, the command shows as not run, and Codex goes on with its answer | By hand in the app |
| E02-REQ-11, Allow | Ask again and press Allow, then ask a third time | The page is downloaded once; the third time the card appears again | By hand in the app |
| E02-REQ-11, Stop | Press Stop while a card is open | The turn ends, the card goes away, and the command did not run | By hand in the app |
| E02-REQ-11, keys | With an empty message box, press Esc on one card and Return on another | The first is denied, the second is allowed | By hand in the app |
| E02-REQ-11, typing | Type text in the message box while a card is open, then press Return | The message is sent to Codex; the card stays open and nothing is allowed | By hand in the app |
| E02-REQ-12 | Press Always Allow on a command, then have Codex run the identical command again | It runs without a card | By hand in the app |
| E02-REQ-12, other command | Then have Codex download another address | The card appears | By hand in the app |
| E02-REQ-12, restart | Quit, reopen, and ask for the first command again | The card appears | By hand in the app |
| E02-REQ-12, other tab | Ask for the first command in a second Codex tab | The card appears | By hand in the app |
| E02-REQ-13 | Ask Codex to let you choose between tea and coffee | The question card shows both choices and a field for another answer; the choices are not repeated as text | By hand in the app |
| E02-REQ-13, answer | Choose coffee and press Answer, once while Codex still works and once after its turn ended | Codex goes on with "coffee" both times | By hand in the app |
| E02-REQ-13, own answer | Type "water" and press Answer | Codex goes on with "water" | By hand in the app |
| E02-REQ-13, skip | Press Skip | The card goes away, and Codex is not left waiting | By hand in the app |
| E02-REQ-13, both forms | A recorded question inside an answer, and one sent as a request | Both show the same card; each answer takes the right way back | Self-check |
| E02-REQ-13, state | Leave the tab while a question is open | The tab and its project say "Needs you" | By hand in the app |
| E02-REQ-14 | A recorded request of an unknown kind, and one that asks to fill in a form or open a website | Both are refused, the turn goes on, and the chat names what was refused | Self-check |
| E02-REQ-15 | Look below the message box of a Codex tab and of a Claude tab | The Codex tab shows "Codex can edit files in this project without asking"; the Claude tab does not | By hand in the app |
| INV-2 | Codex asks AgentPier to renew a sign-in | AgentPier refuses, and opens no file with sign-in data | Self-check |
| INV-3 | Compare checksums of `config.toml` and the `rules` folder of the account before and after Allow and Always Allow | The files are the same | By hand |
| INV-6 | Allow a command in a tab of the second Codex account | It runs in the folder and account of that tab | By hand in the app |
| Restart with an open card | Force-quit while a card is open, reopen | The tab says "Stopped", no card shows, and the command did not run | By hand in the app |
| Older conversation | Continue a Codex conversation from before this change and ask for the download | The card appears | By hand in the app |
| Own rules | Ask for a command that one of Mansour's Codex hooks blocks | No card shows, the command does not run, and Codex explains it | By hand in the app |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added from recorded Codex messages. The recordings hold made-up text only.

Verify: Ask Codex to download a package: the approval card appears, Deny prevents it, and Allow on a second try runs it.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-codex-parity/epic-codex-parity.md, section Requirements
- prd — _bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md, section E02: Codex parity
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=11-342 (Approval Card)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=11-367 (Question Card)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-1740 (04 Codex Conversation & Terminal: permission note)

## Notes

- Decision: 2026-12-26 — Return and Esc act on the card only while the message box is empty, so a message being typed cannot allow a command.
- Decision: 2026-12-26 — A connected tool that asks for a yes or no gets the approval card. Forms and websites are refused.
- Decision: 2026-12-26 — Always Allow counts for the identical request only, because that is what Codex offers for a session.
- Checked: trials on 2026-12-26 with codex-cli 0.180.0, outside the app. Deny, Allow for the session, Stop and a refused request did what the cases say. After a restart Codex asked again. `config.toml` and the rules were unchanged.
- Checked: Codex does not list "allow for this session" or "deny" among its answers for a command (`availableDecisions`), but accepts both. It lists a lasting rule instead, which AgentPier must not send (INV-3).
- Checked: a question came inside an answer (`questions`, with `delivery: "async"`), not as a request. Codex then waited 60 seconds by itself. Sending the answer back was not tried.
- Checked: a request about a file holds no path. The path is in the file change that came before it.
- Not tried: a single Allow, wider access, connected tools, and a question sent as a request.
- Extra check for the high risk: with a card open for a command that creates a file, wait two minutes, switch tabs and minimize the window. The file must not exist before Allow is pressed.
