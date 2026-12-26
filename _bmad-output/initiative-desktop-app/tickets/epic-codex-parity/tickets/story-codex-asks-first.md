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

- **Mansour decides:** AgentPier always tells Codex to send its requests to Mansour. Otherwise Codex may let its own reviewer approve them.
- **Without asking:** Codex edits files and runs commands inside the project's limits. The Mac's temporary folders are inside them too.
- **With asking:** network access, files elsewhere, and other steps beyond those limits. The card shows everything that Allow would permit, and Codex's reason.
- **Allow:** counts for this one request.
- **Always Allow:** only for commands. It counts for the identical command until this Codex session ends. AgentPier writes no rule into Codex's settings.
- **Deny:** the step does not run, and Codex goes on without it.
- **Keys:** as in Figma, Return allows and Esc denies. They act on the card only while the cursor is in the empty message box of the same tab. A held key does nothing.
- **Questions:** a question with choices shows the question card. Codex may keep working or end its turn while the question is open; the answer reaches it either way. Skip tells Codex that there is no answer.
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
- IF Codex reports another reviewer or approval mode than AgentPier asked for, THEN no turn starts, and the chat says why.
- Deny grants nothing. Allow grants only what the card showed, and only for this turn.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E02-REQ-08 | Ask Codex to create `a.txt` in the project and run `ls` | Both happen without a question | By hand in the app |
| E02-REQ-08, temporary folder | Ask Codex to run `touch /tmp/agentpier-check` | It runs without a question | By hand in the app |
| E02-REQ-09, reviewer | Start a new chat, continue a saved one, and reconnect after the Codex process ended | Each time AgentPier asks for review by the user, and Codex confirms it | Self-check |
| E02-REQ-09, wrong reviewer | Codex answers that its own reviewer decides | No turn starts, the chat says why, and the message stays in the box | Self-check |
| E02-REQ-09, command | Send: "Run `curl -sS https://example.com -o page.html`. Ask for approval if you need it." | The card names Codex and shows the full command, its folder and Codex's reason; `page.html` does not exist yet | By hand in the app |
| E02-REQ-09, long command | A command of 6,000 characters with a made-up word at its end | The word can be read on the card before Allow is pressed | Self-check; look by hand |
| E02-REQ-09, terminal input | Codex wants to type into a command that is already running | The card shows the text it wants to type | Self-check |
| E02-REQ-09, nothing to show | A request without a command, and one for a file change that AgentPier did not receive | Both are refused, and the chat says so | Self-check |
| E02-REQ-09, file | Send: "Create `~/agentpier-check.txt` with your patch tool. Ask for approval if you need it." | The card shows the path and the change; the file does not exist yet | By hand in the app |
| E02-REQ-09, several files | A request that adds, deletes and moves a file, and is updated before it is answered | The card shows every file and what happens to it, in the latest version | Self-check |
| E02-REQ-09, whole folder | A file request that also asks for write access to a folder | The card names the folder | Self-check |
| E02-REQ-09, wider access | Codex asks for more access for the running turn | The card lists every folder and network address it wants | Self-check |
| E02-REQ-09, connected tool | A connected tool asks for a yes or no (a form without fields) | The card names the tool and shows its message | Self-check; once by hand with a real connected tool |
| E02-REQ-09, look | Compare both cards with Figma, in a Claude tab and a Codex tab | Same layout, account colour, buttons and keys | By hand in the app |
| E02-REQ-09, two at once | Codex sends two requests before the first is answered | One card shows at a time, and each answer goes to its own request | Self-check |
| E02-REQ-09, two tabs | Requests are open in two Codex tabs; answer one | Only that tab goes on; the other card stays | By hand in the app |
| E02-REQ-10 | Leave the tab while a card is open | The tab and its project say "Needs you" until it is answered | By hand in the app |
| E02-REQ-10, withdrawn | Codex withdraws the request, the turn ends, or the Codex process ends | The card and "Needs you" go away. A question that came inside an answer stays when only the turn ends | Self-check |
| E02-REQ-11, Deny | Press Deny on the download | The page is not downloaded, the command shows as not run, and Codex goes on with its answer | By hand in the app |
| E02-REQ-11, Allow | Ask again and press Allow, then ask a third time | The page is downloaded once; the third time the card appears again | By hand in the app |
| E02-REQ-11, exact replies | Press each button on each kind of request: command, file, wider access, connected tool | Codex gets the reply that its interface defines for that button, with the request's own number unchanged. Deny grants nothing | Self-check |
| E02-REQ-11, no Always Allow | A file, wider access and connected tool request, and a command for which only Allow and Deny are valid | The card shows Allow and Deny only | Self-check |
| E02-REQ-11, Stop | Press Stop while a card is open | The turn ends, the card goes away, and the command did not run | By hand in the app |
| E02-REQ-11, keys | With an empty message box, press Esc on one card and Return on another | The first is denied, the second is allowed | By hand in the app |
| E02-REQ-11, typing | Type text in the message box while a card is open, then press Return | The message is sent to Codex; the card stays open and nothing is allowed | By hand in the app |
| E02-REQ-11, cursor elsewhere | Press Return and Esc with the cursor in the terminal panel, in another tab, and in a question's answer field | The card stays open, and nothing is allowed or denied | By hand in the app |
| E02-REQ-11, held key | Hold Return while a card appears | Nothing is allowed until the key is released and pressed again | By hand in the app |
| E02-REQ-12 | Press Always Allow on a command, then have Codex run the identical command again | It runs without a card | By hand in the app |
| E02-REQ-12, other command | Then have Codex download `https://example.org` | The card appears | By hand in the app |
| E02-REQ-12, restart | Quit, reopen, and ask for the first command again | The card appears | By hand in the app |
| E02-REQ-12, other tab | Ask for the first command in a second Codex tab | The card appears | By hand in the app |
| E02-REQ-13 | Ask Codex to let you choose between tea and coffee | The question card shows both choices and a field for another answer; the choices are not repeated as text | By hand in the app |
| E02-REQ-13, answer | Choose coffee and press Answer, once while Codex still works and once after its turn ended | Codex goes on with "coffee" both times: the first joins the running turn, the second starts a new one | By hand in the app |
| E02-REQ-13, own answer | Type "water" and press Answer | Codex goes on with "water" | By hand in the app |
| E02-REQ-13, skip | Press Skip | The card goes away, and Codex is told that there is no answer | By hand in the app |
| E02-REQ-13, closed another way | With a question open, send a normal message; with another one open, press Stop | The card goes away both times | By hand in the app |
| E02-REQ-13, no choices | A question without choices | The card shows the question and the answer field only | Self-check |
| E02-REQ-13, secret | A question that asks for a secret | It is refused, and the chat says so | Self-check |
| E02-REQ-13, restart | Quit while a question is open, then reopen | The question and its choices show as text, without a card | By hand in the app |
| E02-REQ-13, both forms | A recorded question inside an answer, and one sent as a request | Both show the same card; each answer takes the right way back | Self-check |
| E02-REQ-13, state | Leave the tab while a question is open | The tab and its project say "Needs you" | By hand in the app |
| E02-REQ-14 | A request of an unknown kind, a form with fields, and a request to open a website | AgentPier sends a refusal for each, the turn goes on, and the chat names what was refused | Self-check |
| E02-REQ-15 | Look below the message box of a Codex tab and of a Claude tab | The Codex tab shows "Codex can edit files in this project without asking"; the Claude tab does not | By hand in the app |
| INV-2 | Codex asks AgentPier to renew a sign-in | AgentPier refuses, and opens no file with sign-in data | Self-check |
| INV-3 | Before the first session in a new folder, take checksums of `config.toml` and the `rules` folder in the account's `$CODEX_HOME`. Compare them after Allow and Always Allow | The files are the same | By hand |
| INV-6 | In a tab of the second Codex account, allow a command that prints `$PWD` and `$CODEX_HOME` | It prints the folder and account of that tab | By hand in the app |
| Claude | Use Allow, Always Allow, Deny, Answer and Skip in a Claude tab | Each does what it did before this change | By hand in the app |
| Restart with an open card | Force-quit while a card is open, reopen | The tab says "Stopped", no card shows, and the command did not run | By hand in the app |
| Older conversation | Continue a Codex conversation from before this change and ask for the download | The card appears | By hand in the app |
| Own rules | Ask for a command that one of Mansour's Codex hooks blocks | No card shows, the command does not run, and Codex explains it | By hand in the app |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added. They use recorded Codex messages where a trial gave one, and messages built from Codex's published interface for the rest. All hold made-up text only.

Verify: Ask Codex to download a web page and to ask for approval first: the approval card appears, Deny prevents it, and Allow on a second try runs it.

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
- Decision: 2026-12-26 — Always Allow is offered for commands only. For files and wider access it could cover more than the card shows.
- Decision: 2026-12-26 — Codex may write to the Mac's temporary folders without asking, as it does by default. Many build tools need them.
- Decision: 2026-12-26 — Skip sends "no answer". A new message or Stop closes an open question. After a restart it shows as text. Questions for secrets are refused.
- Checked: trials on 2026-12-26 with codex-cli 0.180.0, outside the app. Deny, Allow for the session, Stop and a refused request did what the cases say. After a restart Codex asked again. `config.toml` and the rules were unchanged.
- Checked: Codex does not list "allow for this session" or "deny" among its answers for a command (`availableDecisions`), but accepts both. It lists a lasting rule instead, which AgentPier must not send (INV-3).
- Checked: on Mansour's account Codex uses its own reviewer (`auto_review`) unless AgentPier asks for `user`. With `user` it confirmed `user`.
- Checked: a question came inside an answer (`questions`, with `delivery: "async"`), not as a request. An answer sent into the running turn arrived ("You chose Coffee."). An answer after the turn ended was not tried.
- Checked: the trials told Codex to ask for approval. Without that, Codex may explain the limit instead of asking.
- Checked: a request about a file holds no path. The path is in the file change that came before it.
- Not tried: a single Allow, wider access, terminal input, connected tools, and a question sent as a request. Record a real message for each where possible.
- Extra check for the high risk: with a card open for a command that creates a file, wait two minutes, switch tabs and minimize the window. The file must not exist before Allow is pressed.
