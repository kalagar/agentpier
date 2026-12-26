---
id: 1
type: spike
title: "Can two Copilot accounts run side by side?"
parent: epic-copilot-accounts
covers: []
okrs: []
invariants: ["INV-2"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-copilot-accounts/epic-copilot-accounts.md"]
after: []
refined: true
hitl: true
risk: low
---

# Can two Copilot accounts run side by side?

## Description

A short trial with Mansour's personal and work Copilot accounts. It shows whether both can answer at the same time, each under its own name, without AgentPier touching a token. It also collects what "Work with Copilot in a tab" needs to know. No app code is written.

**Mansour does:** install the Copilot CLI, sign in to both accounts, and say when that is done. **The builder does:** everything marked "Trial script", in an empty test folder, with a few short messages. They count towards the plan of each account.

## What the result decides

- **Each account stays separate, chosen by its own folder:** AgentPier offers both accounts, set up like the others.
- **Only possible by switching inside Copilot:** AgentPier offers both only if a program can choose the account and see that it is the right one.
- **Not separate, or it cannot be made sure:** AgentPier offers one Copilot account, and E06-REQ-05 is dropped.
- **The connection lacks approvals or continuing:** the epic goes back to Mansour before anything is built.

## Invariants & Boundaries

- Binding invariant: `INV-2` (Hands off logins)
- Out: app code, the installer, and the accounts file.
- Must not change: Mansour's `gh` sign-in and the existing files in `~/.copilot`.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| Install | Mansour installs the Copilot CLI and runs `copilot --version` | 1.0.129 or later | By hand, Mansour |
| Sign in, first account | Run `copilot login` for the personal account, then `/user` in `copilot` | The personal GitHub name shows | By hand, Mansour |
| Sign in, second account | The same with `COPILOT_HOME=~/.copilot-work` and the work account | The work name shows | By hand, Mansour |
| Still separate | Run `/user` again in both folders, also after restarting the Mac | Each folder shows its own account. If both show the last one, the folders do not separate sign-ins | By hand, Mansour |
| Other way | Only if the folders do not separate: keep both accounts in one folder and choose with `/user switch` in two windows | Written down: whether each window keeps its account, and whether a program can choose it at the start | By hand, Mansour, and trial script |
| Side by side | Start one connection (`copilot --acp`) per account and send both a message at the same moment, three times | Both answer every time, and each under its own account | Trial script |
| Which account | Look for a way in which a program sees the account of a connection, without a token | A command or message that names it, or the finding that there is none | Trial script |
| Wrong account, not signed in | Start a connection with an empty `COPILOT_HOME` while `gh` is signed in | Written down: whether Copilot answers with the account of `gh`, and how AgentPier can prevent it | Trial script |
| Wrong account, variable | Start a connection with a made-up value in `GH_TOKEN`, then without this variable | Written down: whether the variable wins over the sign-in, and that removing it is enough | Trial script |
| Sign out | Sign out of the work account with `/logout` | The personal account still answers, and `gh` is still signed in | By hand, Mansour |
| Program can sign in and out | Look for a sign-out and a sign-in state that a program can use | The command, or the finding that Copilot's own window is needed | Trial script |
| Chat | Send a message and record what arrives | Text comes in parts; the messages are kept as made-up examples for later checks | Trial script |
| Models and effort | Ask the connection for its models and effort levels, and choose one of each | Written down: how they are listed and set, and which need a new connection | Trial script |
| Approval | In an empty test folder ask for a command and a file change; answer once with allow and once with reject | Copilot waits each time and does only what was allowed. The offered answers are written down | Trial script |
| Folder trust | Start in a folder that Copilot has never seen | Written down: whether it asks to trust the folder, and what happens without an answer | Trial script |
| Stop | Stop a turn that runs `sleep 60`, then end the connection | Written down: when the command ends | Trial script |
| Continue | End the connection, start a new one and load the conversation; ask for a word given before | It knows the word | Trial script |
| List | List the conversations of a folder through the connection and with `copilot sessions list --json` | Written down: whether folder, title and date are given, and for which kinds of conversation | Trial script |
| Refused | If one account has no Copilot plan or its organisation blocks the CLI, send a message | The exact reason that arrives is written down. Without such an account the case is left open | Trial script |
| INV-2 | Look through the trial script before it runs | It reads and passes on no token, opens no Keychain item, and does not use `--with-token` | By hand |
| Clean up | Compare Mansour's `~/.copilot/instructions.md` and `mcp-config.json` before and after | Unchanged. The test conversations are named in the result | By hand |

"Written down" means in the Notes of the epic, with the Copilot version. An answer "no" is a good result too.

Verify: Two Copilot chats run at once, each reports its own GitHub account, and the result is written in the epic's Notes.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-copilot-accounts/epic-copilot-accounts.md, section Notes
- docs — https://docs.github.com/en/copilot/how-tos/copilot-cli/set-up-copilot-cli/authenticate-copilot-cli
- docs — https://docs.github.com/en/copilot/reference/copilot-cli-reference/acp-server
- docs — https://github.com/github/copilot-cli/blob/main/changelog.md

## Notes

- Assumption: The trial is limited to one working session. What is still open then is written down as open.
- Assumption: The work account gets the folder `~/.copilot-work`, like `~/.claude-work` and `~/.codex-work`.
- Known from GitHub's documentation, not tried: sign-ins are kept in the Keychain under one service name. Whether another `COPILOT_HOME` separates them is not said.
- Known, not tried: the order is `COPILOT_GITHUB_TOKEN`, `GH_TOKEN`, `GITHUB_TOKEN`, saved sign-in, `gh`.
- Checked, 2026-12-26: the Copilot CLI is not installed on this Mac; the newest version is 1.0.129. `~/.copilot` holds files of other tools.
