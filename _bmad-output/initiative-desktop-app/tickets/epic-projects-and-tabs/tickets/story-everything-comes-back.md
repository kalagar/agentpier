---
id: 2
type: story
title: "Everything comes back"
parent: epic-projects-and-tabs
covers: ["E01-REQ-07", "E01-REQ-08", "E01-REQ-13", "E01-REQ-18", "E01-REQ-19", "E01-REQ-20", "E01-REQ-22"]
okrs: ["OKR-2"]
invariants: ["INV-1", "INV-4", "INV-5", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/prd-epic-projects-and-tabs/prd-epic-projects-and-tabs.md"]
after: [1]
refined: false
hitl: false
risk: medium
---

# Everything comes back

## Description

Started chats already come back after a restart. This story brings back the rest, so closing the app, on purpose or not, loses nothing.

- **Still lost today:** tabs whose agent never started, terminal tabs, projects without a started chat, and all unsent text.
- **When it is saved:** as things change, not at quit, so a crash loses nothing older than a second.
- **Terminal tabs:** a fresh shell opens in the same folder. Old output and running commands are gone.
- **Unsent text:** kept in a local file of its own, never in preferences. The draft warnings on quit and on closing a tab go away, and the README line that says prompts are "never stored" changes.
- **Damaged state:** today a file that cannot be read counts as empty and is then overwritten. It must be set aside first.
- **Missing account:** today the chat is skipped, and the next save removes it for good. The tab must stay, show its earlier messages if they can still be read, and name the missing account.
- **Closing the window:** quits the app, unless an agent is working. Today any started chat or unsent text keeps it running.
- **New:** ⇧⌘T reopens the last closed tab, and a log counts the restored and failed tabs.

## Requirements

- **E01-REQ-07 — Restore:** WHEN AgentPier opens, AgentPier shall restore the projects, tabs, tab order and selection from the last run.
- **E01-REQ-08 — Unsent text:** WHEN AgentPier opens, AgentPier shall restore the saved unsent text of each tab.
- **E01-REQ-13 — Damaged state:** IF the saved state cannot be read, THEN AgentPier shall keep the damaged file under another name.
- **E01-REQ-18 — Missing account:** IF the account of a tab is not configured, THEN AgentPier shall refuse to run that tab under another account.
- **E01-REQ-19 — Reopen a tab:** WHEN Mansour presses ⇧⌘T, AgentPier shall reopen the last closed tab.
- **E01-REQ-20 (OKR-2) — Restore count:** WHEN AgentPier opens, AgentPier shall log how many saved tabs it restored and how many failed.
- **E01-REQ-22 — Save as you type:** WHEN Mansour stops typing for one second, AgentPier shall save the unsent text of that tab.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-4` (Close is safe), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder)
- Must not change: The preferences file holds no prompt text; the warning when an agent is still working.
- Must not change: Started chats come back with their conversation, account, model and effort, including those saved by the version before this story.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E01-REQ-07 | Force-quit with a started chat, a tab whose agent never started, a terminal tab and a project without tabs, then reopen | Same projects, tabs, order and selection; the terminal tab has a fresh shell | By hand in the app |
| E01-REQ-08 | Force-quit with unsent text in two tabs, then reopen | Both texts are back in their own tabs | By hand in the app |
| E01-REQ-13 | Replace the saved state with invalid text, then open | The app opens empty and the damaged file exists under another name | By hand in the app |
| E01-REQ-18 | Quit, back up `~/.config/cmux-kit/accounts.json`, remove one account from it, reopen | Its tab names the missing account and does not run under another. With the account back in the file, the tab works after the next reopen | By hand in the app |
| E01-REQ-19 | Close a tab holding unsent text, then press ⇧⌘T | The tab returns with its text | By hand in the app |
| E01-REQ-20 | Reopen after a force-quit | The log shows how many tabs were restored and how many failed | By hand in the app |
| E01-REQ-22 | Type, wait one second, force-quit, reopen | The text is back | By hand in the app |
| Close the window | Close it with only idle tabs and unsent text open; reopen, then close it while an agent works | The first time the app quits without a warning and everything returns on reopening; the second time the app and the agent keep running | By hand in the app |
| INV-1 | Type unsent text, then search the preferences file for it | No match | By hand |
| INV-4 | Force-quit while an agent works, then reopen | The same tabs return | By hand |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent claude` | The installer finishes and the launcher window of the new build opens | By hand |
| INV-6 | Compare the account and folder in the tab with the running process | They match | By hand |

Verify: With two projects, several tabs and a half-written message open, force-quit the app and reopen it: everything is back in the same order.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/epic-projects-and-tabs.md, section Requirements
- prd — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/prd-epic-projects-and-tabs/prd-epic-projects-and-tabs.md, section Rules, edge cases and failure modes

## Notes

- Decision: 2026-12-26 — Saved state, unsent text and the restore log sit in `~/.config/session-composer/`, apart from `preferences.json`; the builder records the file names here.
- Decision: 2026-12-26 — Cut down to what `main` lacks at 169be51. Reference: `composer/Sources/AgentPier/Workspace/SessionHistory.swift` (`SavedSessions`), `SessionStore.swift` (`keepSaved`) and `WorkspaceController.swift` (`restore`). Found by reading the code, not by running it.
- Decision: 2026-12-26 — Unsent text is saved. This replaces the rule in `_bmad-output/plan-session-restore.md` that drafts are not saved.
- Decision: 2026-12-26 — Closing the window quits the app unless an agent is working, so idle tabs never block the cmux launcher. An agent waiting for an answer counts as working. A command running in a terminal tab does not, so it ends. Confirmed by Mansour.
