---
title: "AgentPier opens behind other windows"
ticket: 7
status: done
interactive: true
review: "medium"
baseline_revision: "9c217a6f71fc27defa3f038bb10da76a508f786d"
---

# AgentPier opens behind other windows: result

The desktop app now starts as a normal app. The launcher still becomes a background app before its window opens.

All launches used copies of the app with their own app ID and an empty home folder, on macOS 27.3. A script recorded the active app and the window order. "Before" is a debug build of 7de09c3; "after" is the release bundle.

## Verification & AC Proof

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| BUG-01 | `composer/Sources/AgentPier/App/main.swift:30`, `composer/Support/Info.plist` | `open` on the app with Chrome in front, app not running | In front: before 0 of 4, after 5 of 5. `agentpier --app`: in front in 6 of 6, see below. Dock, Finder and Spotlight: NOT VERIFIED |
| BUG-02 | Same | Same launches | Active: before 0 of 4, after 5 of 5 |
| BUG-03 | No change needed | `open` on the running app behind Chrome | In front and active: before 2 of 2, after 2 of 2 |
| BUG-04 | `composer/Sources/AgentPier/App/main.swift:30` | Launcher started from a Terminal window with `--agent claude` and a ZenTerm marker, builds alternating | In front and active: before 12 of 12, after 12 of 12, without interference. The cmux toolbar and the `agentpier --gui` script: NOT VERIFIED |
| BUG-05 | `composer/Sources/AgentPier/App/main.swift:30` | Activation policy sampled about every 5 ms | No Dock icon while the launcher is open, before and after. After the fix it counts as a Dock app for about 0.03 s at the start. A visible flash: NOT VERIFIED |
| BUG-06 | none | This table | Recorded |
| BUG-07 | none | Does not apply | The defect was in the code |
| INV-5 | `composer/Support/Info.plist` | `./install.sh --yes --home <temporary folder>`; launcher runs above | Exit 0; the launcher opens |

Also run: `swift build`, `AgentPier --self-check` and `./scripts/build.sh --no-install`, all with exit 0. An old copy replaced by the new one under the same path and app ID opened in front in 2 of 2 launches.

Interference: in one earlier run another app came to the front during the launch, and the launcher stayed behind in 2 of 4 "after" launches. Repeated on purpose with Chrome, the launcher stayed behind in 4 of 4 launches before and 4 of 4 after. The fix does not change this.

Accepted: 2026-12-27 — Mansour tried the installed version and confirmed that it works.  There is no automated regression test, because `--self-check` exits before the app starts.

## Review

Medium, one independent reviewer. No blocking defect.

- Fixed: the second, now redundant switch to a normal app in `WorkspaceController.swift` is removed.
- Closed with more tests: interference by a third app, and an upgrade in place.
- Ruling: the 0.03 s as a Dock app is accepted - the desktop app stays behind if `Info.plist` keeps the key - an icon may flash when the launcher starts.
- Found by the review, older than this change: inside a cmux or ZenTerm pane, `agentpier --app` opened the launcher. Fixed here, see below.

## Also fixed: `agentpier --app` inside a pane

Mansour asked for this fix on the same branch on 2026-12-27. `open` passes the pane's environment on, and the app then acted as the launcher. `composer/Support/agentpier:17` now removes `CMUX_SURFACE_ID` and `HC_TERMINAL_ID` first.

The script was run with a temporary home folder and a copy of the app, with Chrome in front and made-up pane IDs:

| Pane ID set | Before | After |
|---|---|---|
| ZenTerm | Launcher window, behind Chrome (1 of 1) | Desktop window, in front (2 of 2) |
| cmux | Launcher window, behind Chrome (1 of 1) | Desktop window, in front (2 of 2) |
| None | Not run | Desktop window, in front (2 of 2) |

A run in a real cmux or ZenTerm pane: NOT VERIFIED. The reviewer proposed this fix, but did not review the finished change.
