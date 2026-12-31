---
title: "Command-Q asks before quitting"
ticket: 16
status: review
---

- `swift build` and `swift run AgentPier --self-check` pass.
- Scratch app, Command-Q posted by the app to itself: one press warned and stayed open, the warning was gone after 3 s, repeated (held) events did nothing, two presses quit.
- Still by hand: a real held key, quit from the menu with the mouse, tabs after reopening, the lost-work question, the launcher.
