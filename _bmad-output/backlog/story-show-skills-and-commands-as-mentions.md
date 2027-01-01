---
tracker_id: ""
id: 0
type: story
title: "Show skills and commands as mentions"
refined: true
hitl: false
risk: low # display only; the message text does not change
context:
  - composer/Sources/AgentPier/Composer/Mentions.swift
  - composer/Sources/AgentPier/Composer/PromptEditor.swift
  - composer/Sources/AgentPier/Workspace/MarkdownView.swift
  - composer/Sources/AgentPier/DesignSystem/TextDirection.swift
---

# Show skills and commands as mentions

## Description

A `$skill` or `/command` in a message shows as a coloured name with a cube icon, as in the Codex and Claude desktop apps.

- **Source:** Mansour, with a screenshot, 2027-01-01.

## Requirements

- **REQ-01 — Input:** The message box shall show a listed `$skill` or `/command` with a cube icon in place of its sign.
- **REQ-02 — Timeline:** A sent message of the user shall show it the same way.
- **REQ-03 — Listed only:** Other words with `$` or `/` shall stay plain.
- **REQ-04 — Text:** Drafts, copy and send shall keep the typed characters.

## Verification

Verify: `cd composer && swift build && swift run AgentPier --self-check`.

## Notes

- Figma has no design for this; it follows the screenshot and uses the theme's `codeKeyword` colour.
- Limit: Backspace deletes one character, not the whole name.
