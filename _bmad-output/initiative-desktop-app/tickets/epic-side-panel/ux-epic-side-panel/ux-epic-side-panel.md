---
title: "Side panel"
template: ux-epic
version: 1.1.0
category: ux-product
companions: [EXPERIENCE.md]
sources: ["../epic-side-panel.md", "../prd-epic-side-panel/prd-epic-side-panel.md", "../../../../../composer/Sources/AgentPier/DesignSystem/Theme.swift", "../../../../backlog/ux-quick-mcp-and-worktrees/EXPERIENCE.md"]
status: final
created: "2026-12-27"
updated: "2026-12-27"
---

# Side panel

## Table of Contents

- [Context and inherited system](#context-and-inherited-system): what this builds on
- [Screens and IA](#screens-and-ia): the Figma frames
- [Flows and journeys](#flows-and-journeys): the panel in use
- [States and edge cases](#states-and-edge-cases): empty, loading and failed
- [Component and visual deltas](#component-and-visual-deltas): new parts
- [Microcopy and accessibility](#microcopy-and-accessibility): texts and keys
- [Mockups and visual references](#mockups-and-visual-references): the sketches
- [System impact and deferred](#system-impact-and-deferred): what changes elsewhere
- [Open questions](#open-questions): what is settled and what is left

## Context and inherited system

This is the design for the epic [Side panel](../epic-side-panel.md) (E07) and its [PRD](../prd-epic-side-panel/prd-epic-side-panel.md). The main area holds only chats. Everything beside a chat is a tab in the right side panel.

The behaviour is in [EXPERIENCE.md](EXPERIENCE.md). The look is in Figma. Colours, type and spacing come from `Theme`, so there is no `DESIGN.md`.

## Screens and IA

| Frame | Shows | Story |
|---|---|---|
| [04e Terminals](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=61-2316) | The tab row with more tabs than fit | 7.1 |
| [04f New Tab Menu](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=61-2539) | "+" asks for the type | 7.1 |
| [04g Empty](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=61-2855) | A chat without side panel tabs | 7.1 |
| [04l Close Running Terminal](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=61-3138) | The question before a command stops | 7.1 |
| [04h Changes](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=62-2946) | This chat's edits | 7.2 |
| [04i Browser](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=62-3505) | A page beside the chat, in a wider panel | 7.3 |
| [04j Browser, Page Fails](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=62-3768) | The reason, with the address kept | 7.3 |
| [04k Side Chat](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=62-3168) | A question beside a working agent | 7.4 |
| [04m MCP Servers](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=62-3339) | The approved MCP list in the new tab row | MCP story |
| [12 Side Panel States](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=63-3765) | Empty, loading and failed states | All |

Each requirement is mapped to its surface in [EXPERIENCE.md](EXPERIENCE.md#surfaces).

## Flows and journeys

The four journeys of the PRD are in [Key flows](EXPERIENCE.md#key-flows).

## States and edge cases

All states and exact texts are in [State patterns](EXPERIENCE.md#state-patterns).

## Component and visual deltas

New on the Components page in Figma. All use the existing colours and text styles:

| Component | Use |
|---|---|
| [Side Tab](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=60-2363) | A tab in the panel: default, hover, selected, focused |
| [Side Panel Menu](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=60-2365) | The types under "+" |
| [Browser Bar](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=60-2450) | Back, forward, reload, address, open in the default browser |
| [Panel Message](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=60-2470) | Why a tab is empty or failed, with at most one button |

Six icons are also new: side chat, browser, changes, MCP, back and forward. The app uses the matching Apple symbols.

## Microcopy and accessibility

- Texts say what happened and what to do next. They name the agent, folder or program.
- Keys, focus and VoiceOver are in [Keyboard and accessibility](EXPERIENCE.md#keyboard-and-accessibility).

## Mockups and visual references

Two Google Stitch sketches came first and are only for reference: the [tab row and menu](imports/stitch-side-panel-tabs.png) and the [browser](imports/stitch-side-panel-browser.png). Their main tabs and accounts are not AgentPier's. Figma wins.

## System impact and deferred

- **Older frames:** 01 to 04d still show terminals as main tabs and the fixed switch. They were not changed. For the panel, the new frames count.
- **MCP list:** 04m replaces the panel header of the approved 04b. The list is unchanged.
- **Light mode:** not drawn. The parts use colours that have a light value.
- **Deferred:** moving tabs by dragging, and bringing back a single closed side panel tab.

## Open questions

Mansour approved the frames and the proposals on 2026-12-27. The decisions are in [EXPERIENCE.md](EXPERIENCE.md).

Still open before story 7.4, not part of the look: may a side chat run commands, and does 7.4 replace the older story "Ask a side question with /btw"? Owner: Mansour.
