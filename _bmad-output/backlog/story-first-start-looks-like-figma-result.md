---
title: "The first start looks like Figma"
ticket: "story-first-start-looks-like-figma"
status: done
interactive: true
review: "none"
baseline_revision: "0fd9c8a"
---

## Verification & AC Proof

`swift build` and `swift run AgentPier --self-check` passed. A scratch copy without
projects, with a stub `claude`, was captured and compared with Figma frame 07.

| ID | Implementation | Executed test | Observed result |
|---|---|---|---|
| REQ-01 | `FirstRunView.swift`, `WorkspaceView.swift` | Window capture | Texts, order and colours match; see Rulings |
| REQ-02 | `FirstRunView.swift`, Add Project button | NOT VERIFIED (click and ⌘O) | - |
| REQ-03 | `FirstFolderDrop` | NOT VERIFIED | - |
| REQ-04 | `FirstFolderDrop` | NOT VERIFIED | - |
| REQ-05 | `AuthModel.checkSignIns` | Window capture | States show; not compared with Settings |
| REQ-06 | `WorkspaceController.signIn` | NOT VERIFIED (real sign-in) | - |
| INV-2 | No login or token is read | Code review | Sign-in runs through the CLI |

## Rulings

- Ruling: Copilot is listed, as in Settings, though the frame does not draw it.
- Ruling: the sidebar has no line above "Settings", unlike the frame; the sidebar was left as it was.
- Ruling: a drop adds a project only while there is none, so chats keep taking files.

Marked done by Mansour, 2026-12-31. The rows above that say NOT VERIFIED were not run by the builder.
