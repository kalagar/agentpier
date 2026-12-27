---
id: 2
type: story
title: "Work with Copilot in a tab"
parent: epic-copilot-accounts
covers: ["E06-REQ-01", "E06-REQ-02", "E06-REQ-03", "E06-REQ-04", "E06-REQ-05", "E06-REQ-06", "E06-REQ-07", "E06-REQ-08", "E06-REQ-09", "E06-REQ-10", "E06-REQ-11", "E06-REQ-12", "E06-REQ-13", "E06-REQ-14", "E06-REQ-15", "E06-REQ-16", "E06-REQ-20"]
okrs: []
invariants: ["INV-1", "INV-2", "INV-3", "INV-4", "INV-5", "INV-6", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-copilot-accounts/epic-copilot-accounts.md"]
after: [1, "2.2"]
refined: false
hitl: false
risk: high
---

# Work with Copilot in a tab

## Description

Mansour chooses a Copilot account for a tab and works with it as with Claude or Codex.

- **Accounts:** the installer sets up none, one or two. They show in the account menu and in the Accounts window. Sign-in and sign-out run through Copilot itself.
- **Always the shown account:** if it is not signed in, the tab says so. Copilot never answers under another GitHub account.
- **Chat:** text arrives live, Stop ends the turn, and approvals use the same card.
- **After a restart** the tab is back with its conversation.
- **Not included:** Copilot in the cmux toolbar and launcher, suggested replies, images and file mentions.

**Draft until the trial is done.** "Can two Copilot accounts run side by side?" settles E06-REQ-05 and how the account is chosen, checked and signed out. The cases on these points may change then.

## Requirements

- **E06-REQ-01 — Choose Copilot:** AgentPier shall list each Copilot account in the account menu of a new session.
- **E06-REQ-02 — Add an account:** The installer shall ask how many Copilot accounts to set up, with 0 as the default.
- **E06-REQ-03 — Sign in and out:** AgentPier shall sign a Copilot account in or out through the Copilot CLI.
- **E06-REQ-04 — Sign-in state:** The Accounts window shall show whether each Copilot account is signed in.
- **E06-REQ-05 — Side by side:** WHILE two Copilot tabs use different accounts, AgentPier shall keep each tab on its own account.
- **E06-REQ-06 — CLI missing:** IF the Copilot CLI is not installed, THEN AgentPier shall say so in the new session view.
- **E06-REQ-07 — Not allowed:** IF GitHub refuses the account, THEN AgentPier shall show GitHub's reason in the tab.
- **E06-REQ-08 — Live text:** WHILE Copilot writes an answer, AgentPier shall show the text as it arrives.
- **E06-REQ-09 — Same choices:** AgentPier shall run each Copilot tab with the account, model, effort and folder shown in that tab.
- **E06-REQ-10 — Stop:** WHEN Mansour presses Stop, AgentPier shall end the current Copilot turn.
- **E06-REQ-11 — Ask first:** WHEN Copilot requests an approval, AgentPier shall show the approval card in its tab.
- **E06-REQ-12 — Pass on the answer:** WHEN Mansour answers an approval, AgentPier shall send that answer to Copilot.
- **E06-REQ-13 — Unknown request:** IF Copilot sends a request that AgentPier does not support, THEN AgentPier shall refuse it.
- **E06-REQ-14 — Connection lost:** IF the Copilot process ends during a turn, THEN AgentPier shall show the reason in its tab.
- **E06-REQ-15 — After a restart:** WHEN AgentPier opens again, AgentPier shall restore each Copilot tab with its conversation.
- **E06-REQ-16 — Launcher:** The cmux toolbar and launcher shall leave out Copilot accounts.
- **E06-REQ-20 — Permission level:** WHEN Mansour picks a permission level in a Copilot tab, AgentPier shall run that tab with it.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-4` (Close is safe), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: Claude and Codex tabs, and the approval card.
- Must not change: Mansour's `gh` sign-in.
- AgentPier never passes a token on. It starts Copilot without the variables that would replace the account's sign-in.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E06-REQ-01 | Open the account menu of a new tab with two Copilot accounts set up | Both show after Claude and Codex, with the Copilot logo, their name, their description and the next free shortcut; "Preview" is gone | By hand in the app |
| E06-REQ-01, none | Open it without a Copilot account in the accounts file | No Copilot entry, and nothing else changed | By hand in the app |
| E06-REQ-02 | Run the installer in a temporary home, choose 2 Copilot accounts and give names | It asks after Codex; both accounts are in the accounts file with their own folders | By hand |
| E06-REQ-02, default | Press Return at the question; also run it with `--yes` | No Copilot account is set up | By hand |
| E06-REQ-02, wrong input | Answer 3, then a word | It says which numbers are possible, like the question for Codex | By hand |
| E06-REQ-02, saved accounts | Run it over a home with saved Claude and Codex accounts, first plainly, then with `--reconfigure` | The first run keeps the accounts and does not ask. The second asks for Copilot too, and afterwards all chosen accounts are there | By hand |
| E06-REQ-02, CLI missing | Choose one account on a Mac without the Copilot CLI | The installer names the command that installs it and does not install it itself | By hand |
| E06-REQ-03 | Sign in to the work account from the Accounts window | Copilot's own sign-in runs in the sign-in window; afterwards the account shows as signed in | By hand in the app |
| E06-REQ-03, sign out | Sign out of the work account and confirm | It shows as signed out. The personal account and `gh` are still signed in | By hand in the app |
| E06-REQ-03, given up | Close the sign-in window halfway | The account shows as signed out, and no Copilot process stays | By hand in the app |
| E06-REQ-04 | Compare the Accounts window with one account signed in and one signed out | Each row shows the right state, with the same signs as for Claude and Codex | By hand in the app |
| E06-REQ-04, cannot tell | The state cannot be found out, or takes longer than 15 seconds | "Could not check", never "Signed in" | Self-check |
| E06-REQ-04, only gh | The account is signed out while `gh` is signed in | "Signed out" | By hand in the app |
| E06-REQ-05 | Ask both accounts at the same time, in two tabs of one project | Both answer, and each tab is on the GitHub account that it shows | By hand in the app |
| E06-REQ-05, sign out one | Sign out of the work account while the personal tab writes | The personal tab goes on without a break | By hand in the app |
| E06-REQ-05, own settings | Look at how each tab's process is started | It has the folder of its account, and none of the variables `COPILOT_GITHUB_TOKEN`, `GH_TOKEN` and `GITHUB_TOKEN` | Self-check |
| E06-REQ-05, not signed in | Send a message with a signed-out account while `gh` is signed in | No answer under the account of `gh`. The tab says that the account is not signed in, and the message stays | By hand in the app |
| E06-REQ-06 | Choose a Copilot account without the CLI | The new tab says that the Copilot CLI is not installed and how to install it; sending is not possible, and the text stays | By hand in the app |
| E06-REQ-06, installed later | Install it and return to AgentPier | The message is gone without a restart | By hand in the app |
| E06-REQ-06, too old | A Copilot version that does not know the connection | The tab says that Copilot has to be updated | Self-check |
| E06-REQ-07 | GitHub refuses the account: no plan, blocked by the organisation, limit reached | The tab shows GitHub's own words, and the message is back in the box | Self-check, with recorded messages |
| E06-REQ-08 | Ask for a long answer | The text appears bit by bit and is complete at the end | By hand in the app |
| E06-REQ-08, tools | Ask Copilot to read a file, change one and run a command | Each shows as a card like those of Claude and Codex, with its result | By hand in the app |
| E06-REQ-08, unknown parts | Copilot sends a kind of update that AgentPier does not know | It is skipped, and the answer goes on | Self-check |
| E06-REQ-08, tab in the back | Let two Copilot tabs and a Claude tab answer at once | Every text ends up in its own tab; the states in the tabs are right | By hand in the app |
| E06-REQ-09 | Choose the work account, a model, an effort level and a project, and ask for the folder | The answer comes from what the tab shows | By hand in the app |
| E06-REQ-09, lists | Open the model and effort menus | They show what Copilot offers this account, with "Auto"; effort shows only for models that have it | By hand in the app |
| E06-REQ-09, model gone | A saved model that Copilot no longer offers | The tab says so before anything is sent, as for the other accounts | Self-check |
| E06-REQ-09, new folder | Start in a folder that Copilot has never seen | If Copilot asks whether to trust it, the question shows in the tab. AgentPier never trusts a folder by itself | By hand in the app |
| E06-REQ-10 | Press Stop during a long answer, then send another message | The answer ends, and the next one comes in the same conversation | By hand in the app |
| E06-REQ-10, command | Press Stop while Copilot runs `sleep 60` | The command is ended too | By hand in the app |
| E06-REQ-10, message while working | Send a message while Copilot works | It is taken as in a Claude tab, and the running answer is not cut off | By hand in the app |
| E06-REQ-11 | Ask Copilot to run a command and to change a file | The card shows the full command or the change, in Copilot's colour. Nothing is done before the answer | By hand in the app |
| E06-REQ-11, only reading | Ask Copilot to run `ls` | It asks, or runs without a question, exactly as the result of the trial says | By hand in the app |
| E06-REQ-11, state | Leave the tab while a card is open | The tab and its project say "Needs you" | By hand in the app |
| E06-REQ-11, two at once | Copilot sends two requests | One card at a time, and each answer goes to its own request | Self-check |
| E06-REQ-11, withdrawn | The turn or the process ends while a card is open | The card and "Needs you" go away | Self-check |
| E06-REQ-12 | Answer one card with Allow and one with Deny | The first is done, the second is not, and Copilot goes on | By hand in the app |
| E06-REQ-12, Always Allow | Copilot offers it for one request and not for another | The button shows only on the first. The same action then needs no card in this tab, and after a restart it does | By hand in the app |
| E06-REQ-12, exact replies | Press each button for each combination of answers that Copilot offers | Copilot gets exactly the answer that belongs to the button. Without a matching answer the button is missing | Self-check |
| E06-REQ-12, Stop | Press Stop while a card is open | Copilot is told that the request was cancelled, and nothing is done | Self-check, and by hand |
| E06-REQ-12, keys | Press Return and Esc on a card, with an empty box and with text in it | The same rules as for the cards of Claude and Codex | By hand in the app |
| E06-REQ-13 | A request that AgentPier does not know, such as a form or access to a terminal | It is refused, the chat names it, and the turn goes on | Self-check |
| E06-REQ-14 | End the Copilot process during an answer | The tab says "Stopped" with the reason; what was written stays, and the next message continues the conversation | By hand in the app |
| E06-REQ-14, at the start | The process ends before its first answer | The reason shows, and the message is back in the box | Self-check |
| E06-REQ-14, silent | Copilot does not react to the start for 30 seconds | The tab says so, the message is back, and no process stays | Self-check |
| E06-REQ-15 | Quit with two Copilot tabs, reopen, and ask each for a word given before | Account, model, effort and earlier messages are back, and each knows its word | By hand in the app |
| E06-REQ-15, no doubles | Send a message in a restored tab | Earlier messages show once | Self-check, and by hand |
| E06-REQ-15, gone | Delete a conversation in Copilot, then reopen its tab | The tab says that it cannot be continued and offers a new chat | By hand in the app |
| E06-REQ-15, used elsewhere | Continue a conversation that is open in a terminal | Copilot's reason shows, and the message stays | By hand in the app |
| E06-REQ-15, preview tab | Reopen a tab that was left as a Copilot preview with text | The text is back; an account can be chosen, and the text can be sent | By hand in the app |
| E06-REQ-15, account removed | Take the Copilot accounts out of the accounts file and reopen | The tab names the missing account and starts nothing under another one | Self-check |
| E06-REQ-16 | Install into a temporary home with two Copilot accounts; look at the cmux files, the launcher and the text launcher | No Copilot account anywhere, and Codex is not offered twice | By hand |
| E06-REQ-16, only Copilot | Install into a temporary home whose accounts file holds only a Copilot account | The installer finishes; the launcher says that it has no account and does not crash | By hand |
| E06-REQ-20 | Pick each level that the trial lists, then ask for a file change | Copilot asks, or does not ask, as the level says | By hand in a test project |
| Not in Copilot tabs | Look for suggestions, the paperclip and the `@` list in a Copilot tab; paste an image | None of them is there, and pasting an image does nothing. ↑ recalls messages if this is built | By hand in the app |
| Claude and Codex | Chat, approve, stop and restart in a Claude and a Codex tab | Everything as before | By hand in the app |
| INV-1 | Send a made-up word, leave another one unsent and quit. Search `preferences.json` in `~/.config/session-composer/` for both | No match | By hand |
| INV-2 | Watch which files AgentPier opens during sign-in, state, chat and sign-out | No sign-in file and no Keychain item. No token is in a command, a log or the environment that AgentPier sets | By hand |
| INV-3 | Compare the settings files in both Copilot folders before and after chats, approvals and a change of model | AgentPier wrote to none of them. What Copilot itself changes is named in the result | By hand |
| INV-4 | Force AgentPier to quit while Copilot works, then reopen | The tab is back, says "Stopped", and offers to continue. No Copilot process works on | By hand in the app |
| INV-6 | Let a tab of each account print `$COPILOT_HOME` and the folder | Both are those of the tab | By hand in the app |
| INV-7 | Reopen with two Copilot tabs and wait one minute | No message is sent and nothing runs | By hand in the app |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent codex` | The installer finishes. The launcher opens with Codex chosen and can start a session | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added. They use the messages recorded in the trial, with made-up text.

Verify: Open a Copilot tab beside a Claude tab, ask it to change a file and run a command, answer the approval, restart, and continue.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-copilot-accounts/epic-copilot-accounts.md, section Requirements
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=25-1836 (03c New Session / Copilot)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-1478 (03 New Session: account menu)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-2605 (08 Accounts Settings)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=11-342 (Approval Card)
- related — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/tickets/story-each-tab-follows-its-provider.md
- docs — https://docs.github.com/en/copilot/reference/copilot-cli-reference/acp-server
- docs — https://agentclientprotocol.com/protocol/tool-calls

## Notes

- Decision: 2026-12-26 — The accounts are called "Copilot" (Personal account) and "Copilot Work" (Work account), both with the logo and purple of frame 03c. Shortcuts go on after the last Codex account, so ⌘5 and ⌘6 today. Figma draws one Copilot tab, but no Copilot account in the menu or in the Accounts window.
- Assumption: The line in the Accounts window becomes "Sign-in runs through Claude Code, Codex and Copilot."
- Decision: 2026-12-26 — Stop also ends a running command, as in a Codex tab. By GitHub's changelog Copilot itself lets it go on.
- Known, not tried: Copilot offers "Always allow" only where it is permitted for the session (by the changelog since 1.0.115 at the latest).
- Known, not tried: Copilot refuses to continue a conversation that another Copilot process uses (1.0.108).
- For the builder: many places treat every account that is not Claude as Codex, such as sign-in, model lists, the start of a chat and the cmux files. Each has to name Copilot or leave it out.
- For the builder: this story is large. If the trial brings surprises, split accounts and sign-in from the chat.
