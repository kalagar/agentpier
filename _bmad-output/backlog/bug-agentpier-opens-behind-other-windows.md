---
id: 7
type: bug
title: "AgentPier opens behind other windows"
covers: []
invariants: ["INV-5"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: true
hitl: false
risk: medium
severity: P2
---

# AgentPier opens behind other windows

## Description

When Mansour opens AgentPier, its window stays behind the app that was in front. Mansour must click AgentPier again to see it. The window must come to the front on the first try.

## Reproduction

1. Quit AgentPier.
2. Put another app in front, for example Chrome.
3. Open AgentPier.

Actual: the window opens directly behind the other app, and the other app stays active. Expected: the AgentPier window is in front and active.

Reproduced on 2026-12-27 on macOS 27.3 with a debug build of commit 7de09c3. The build ran as a separate copy with its own app ID and an empty home folder, and was started with `open`:

| Case | Launches | In front |
|---|---|---|
| AgentPier not running | 4 | 0 |
| AgentPier already running, Finder in front | 2 | 2 |

## Cause Hypothesis

AgentPier starts as a background app, for the cmux launcher. The desktop app changes to a normal app only after the launch has begun. macOS then appears to ignore its request to come to the front.

Two places declare the background app: the `LSUIElement` key in `Info.plist` and the activation policy in `main.swift`. Tests in the copy, three launches each:

| Normal app from the start in | In front |
|---|---|
| `Info.plist` only | 0 of 3 |
| `main.swift` only, desktop app | 0 of 3 |
| Both | 3 of 3 |

The launcher window uses the same `Info.plist`. The effect of a change there on the launcher was not tested.

## Acceptance Criteria

- **BUG-01 — In front:** WHEN Mansour opens AgentPier while it is not running, the AgentPier window shall be in front of all other app windows.
- **BUG-02 — Active:** WHEN the window has opened, AgentPier shall be the active app without a further click.
- **BUG-03 — Already running:** WHEN Mansour opens AgentPier while it is running behind another app, its window shall come to the front.
- **BUG-04 — Launcher in front:** WHEN the cmux toolbar or `agentpier --gui` opens the launcher, the launcher window shall be in front and active.
- **BUG-05 — Launcher in the Dock:** WHILE the launcher is open, it shall show the same Dock behavior as before the fix.
- **BUG-06 — Regression check:** The implementer shall record the launch results from before and after the fix in the result file.
- **BUG-07 — No-change proof:** IF the reproduction passes on current code, THEN the implementer shall record the proof in the result file.

Verify:

| Check | Action | Expected |
|---|---|---|
| BUG-01, BUG-02 | With Chrome in front, open AgentPier five times from the Dock, Finder, Spotlight and `agentpier --app`; quit it between tries | In front and active every time |
| BUG-03 | Put Chrome in front of the running app and open AgentPier again | In front and active |
| BUG-04, BUG-05 | Open the launcher from cmux and with `agentpier --gui`, before and after the fix | In front and active; same Dock behavior |

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants

## Notes

- Source: Mansour, by voice, 2026-12-27: "it is not coming to the foreground of my desktop and stay in the background, and I need to click on it again to be able to see it".
- Decision: 2026-12-27 — Severity P2, because a second click is a way around it.
- Decision: 2026-12-27 — Risk medium, because the launcher and the desktop app share the startup settings.
- For the builder: there is no test target, and `--self-check` exits before the app starts, so check launches by hand or with a script. Test in a copy with its own app ID and home folder, because a second instance with the same ID only focuses the first.
