---
epic: epic-history-and-resume
date: 2026-12-27
verdict: accepted-with-open-items
criteria: declared
headless: false
---

# History and resume: retrospective

**Accepted with open items**, decided by Mansour on 2026-12-27. The machine verdict was "rejected". All tickets are done. One "Done when" point has no evidence: a real Claude and a real Codex conversation from a terminal, continued in a tab. Three more are only partly shown. They stay open under Verdict.

## Epic summary

| Ticket | Status | Range | Notes |
|---|---|---|---|
| 3.1 [Past conversations in each project](tickets/story-past-conversations-in-each-project.md) ([result](tickets/story-past-conversations-in-each-project-result.md)) | done | `cf41351..4df298d` | Pull request 10. Four review findings, all fixed |
| 3.2 [Find anything with ⌘K](tickets/story-find-anything-with-k.md) ([result](tickets/story-find-anything-with-k-result.md)) | done | `a20e981..7de09c3` | Pull request 11. Four review findings, all fixed |
| 3.3 [Clicking under Earlier again opens more tabs](tickets/bug-clicking-under-earlier-again-opens-more-tabs.md) ([result](tickets/bug-clicking-under-earlier-again-opens-more-tabs-result.md)) | done | `dcf7cb6` | Found by Mansour after both stories were merged. No separate review. The new self-check was run for this retrospective without the fix, and it fails there as it should |

- **Unfinished tickets:** none. **Still at `built`:** none.
- **Sources checked:** the epic, the three tickets and their results, both pull requests, the git history, `deferred-work.md`, the Codex parity retrospective, AGENTS.md, both READMEs, and the session logs of 3.1, 3.2 and 3.3. The logs of three earlier stories were searched for test setup only.
- **From the last retrospective:** the self-check has its own file (`a990520`), and the card problems were fixed (`5b1e786`). Its rule to record hand tests in the tester's words was followed in 3.3.

## What happened with the bug

1. The story asked for it: open conversations "are left out" of "Earlier". So a clicked row disappeared and the next one moved under the pointer.
2. While building 3.1, the live test showed that a double click opened two conversations. The log names the reason, "the list shifts under the pointer" (session `903a84af`, 13:02).
3. The fix ignored double clicks. Slow clicks still opened one conversation after another, and the review did not question it.
4. Pull request 10 was merged at 13:19, and Mansour asked for the build to test it a minute later. The bug was reported about an hour after the merge.

## Environment improvements

Mansour approved all five on 2026-12-27, and they are applied. Numbers 4 and 5 are in the user's own skill, outside this repository.

| # | Improvement | Action | Source |
|---|---|---|---|
| 1 | A script that runs the current code beside the installed app, with its own home folder | Add `composer/scripts/scratch-app.sh`, and one line in AGENTS.md | Five stories in a row set this up again: sessions `4f0c2c27`, `70130bc4`, `9c73180a`, `903a84af`, `80eceaf8`. The results of 3.1 and 3.2 both say that their test setup is not in the repository |
| 2 | Two review rules: fix the cause and not one way to trigger it; check what selecting a tab changes | Add `REVIEW.md` | The bug above; the first two review findings of 3.2 |
| 3 | The self-check is described as a check of saved conversations only. It now also covers past conversations, tabs, search and approvals | Tighten one line each in AGENTS.md and README.md | `checkPast`, `checkPastTabs`, `checkSearch` and `checkCodex` in `SelfCheck.swift` |
| 4 | `ship-pr` names a `tickets.py` that does not exist | Correct the path in the user's own skill | Session `80eceaf8`; `~/.claude/skills/bmad-agent-po/scripts/` has no such file |
| 5 | Offer a hand test before the merge, not after it | Add one step to `ship-pr` | The bug above. New chat, provider look and zoom were tested by hand before their merge |

The script was tried on the merged code: 14 seconds to a running app, with its files only in its own home folder.

**Considered and left out:** a CI job. Neither pull request had any checks, but the self-check was run by hand each time, and no broken build reached `main` in this epic. It would not have caught the bug, because the story asked for that behaviour.

## Optional code follow-ups

- The self-check takes about 30 seconds and uses the processor for about a quarter of that time. Running its waiting parts side by side could shorten it.
- Open from 3.1: a Codex older than 0.180.0 may reject the sort order, and arrow keys under "Continue in" with several new tabs are not settled.

## Verdict

**Accepted with open items**, decided by Mansour on 2026-12-27. On the declared criteria alone, the machine verdict was "rejected".

| Done when | Result | Evidence |
|---|---|---|
| A Claude and a Codex conversation from a terminal, a week old, each open in a tab and continue | **Not shown** | Both results: NOT VERIFIED with real agents |
| A closed tab is found again, also after a restart | Mostly shown | 3.1, live with stub agents: close, quit, start, click. Continuing with a real agent was not checked |
| A conversation in another project is found with ⌘K by a title word | Met | 3.2, live with 1,806 made-up conversations |
| The app stays usable while it reads the lists | Partly shown | 3.2: typing in the search while the lists load. Typing in a chat and switching tabs during a slow read: NOT VERIFIED in 3.1 |
| No title or message text in AgentPier's own files | Met | Both stories, in a scratch copy with open tabs. For this retrospective, 1,261 real Claude titles were searched in the installed app's settings and state files: no match. No tab was saved at that time, and Codex titles were not included |
| The cmux launcher and installer still work | Half shown | The installer passes and the launcher process starts. Its window was not checked |

**Open items:**

1. Open one Claude and one Codex conversation that began in a terminal last week, and send a message in each.
2. Close one of these tabs, restart AgentPier, open it again under "Earlier", and send a message.
3. While the lists load after a start, type in a chat and switch tabs.
4. Open the launcher from cmux and start a session.

OKR-1 and OKR-2 need days of use and are not part of this verdict.
