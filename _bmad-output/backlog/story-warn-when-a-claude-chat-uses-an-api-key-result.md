---
title: "Warn me when a Claude chat would use an API key instead of my plan"
ticket: 21
status: done
interactive: true
baseline_revision: "c8f9970"
---

## Verification & AC Proof

Commands, run in `composer/`: `swift build` (exit 0), `swift run AgentPier --self-check` (exit 0, "Self-check passed.").

| ID | Implementation | Executed Test / Command | Observed Result |
|---|---|---|---|
| REQ-01, REQ-02 | Workspace/KeyWarning.swift, ChatView.swift, SideChatView.swift | SelfCheckSlash; `claude` 2.1.358 with a made-up key | Source name read. Line on screen: NOT VERIFIED |
| REQ-03 | KeyWarning.swift | SelfCheckSlash | An account without a source clears it |
| REQ-04 | KeyWarning.swift keeps the source name only, in memory | source read | Search of preferences and logs: NOT VERIFIED |
| INV-2, INV-3 | no code writes settings or sign-in | source read | Before and after comparison: NOT VERIFIED |
| INV-5 | installer and launcher unchanged | none | NOT VERIFIED |

Known limit: a message sent before Claude's startup reply arrives goes out before the warning shows.

Mansour asked to mark the ticket done on 2026-12-31.
