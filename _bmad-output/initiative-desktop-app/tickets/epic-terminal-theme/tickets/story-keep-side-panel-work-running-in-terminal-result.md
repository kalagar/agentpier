---
title: "Keep side panel work running in Terminal"
ticket: 3
status: built
review: medium
baseline_revision: "1f04509afe1612b4d2911a3e4b310fcfb6b733c5"
---

## Verification & AC Proof

| ID | Implementation | Check | Result |
|---|---|---|---|
| E10-REQ-11 | SidePanel.swift:329,445 | Compared all five Figma frames and reviewed native controls | Terminal uses compact gaps and the agent underline. Scratch launched but capture failed with -3811. Visual and VoiceOver checks NOT VERIFIED. |
| E10-REQ-12 | SidePanel.swift:367 | swift run AgentPier --self-check | Passed with a sandbox warning. Live PID, selection, width, hidden panel, browser, diff, MCP and pending side chat NOT VERIFIED. |
| E10-REQ-13 | SidePanel.swift:445 | Reviewed Default fill and stable tab IDs | Force quit and idle resume NOT VERIFIED. |
| OKR-1 | SidePanel.swift:329 | Scratch launch | Daily work NOT VERIFIED. |
| OKR-2 | SidePanel.swift:367 | Scratch launch | Lost conversation count NOT VERIFIED. |

## Review

Medium independent two-pass review found one issue. The selected tab could scroll out of sight when gaps widen. Added the gap to the scroll trigger and reran the self-check successfully. Live checks remain open.
