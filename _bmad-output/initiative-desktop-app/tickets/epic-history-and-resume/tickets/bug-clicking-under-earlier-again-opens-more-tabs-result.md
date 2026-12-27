---
title: "Clicking under Earlier again opens more tabs"
ticket: 3
status: done
---

# Clicking under Earlier again opens more tabs: result

Self-check is `cd composer && swift run AgentPier --self-check`. Source paths are relative to `composer/Sources/AgentPier/`.

| ID | Implementation | Check | Observed Result |
|---|---|---|---|
| BUG-01 | `Workspace/PastList.swift` | Mansour, in the installed app, 2026-12-27 | "It works" |
| BUG-02 | `Workspace/WorkspaceController.swift`, unchanged | Self-check; Mansour, in the installed app | Opening it again selects its one tab |
| BUG-03 | `Workspace/SearchPalette.swift` | Self-check | The project's palette lists the open conversation. A click on "Show all": NOT VERIFIED |
| BUG-04 | `Workspace/SelfCheck.swift` | Self-check | Passes. A run without the fix: NOT VERIFIED |
| BUG-05 | none | Does not apply | The defect was in the code |

No separate code review was made.
