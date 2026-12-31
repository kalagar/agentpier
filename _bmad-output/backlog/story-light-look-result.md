---
title: "AgentPier has a light look"
ticket: 5
status: done
interactive: true
review: "medium"
baseline_revision: "af3f8a730d2d5631cbbbdba29978880211c4cecc"
---

## Decisions

- 2026-12-31, Mansour: a Look setting in Settings (System, Light, Dark). Dark is the default.
- 2026-12-31, Mansour: the Terminal theme also goes light.

## Verification & AC Proof

| ID | Implementation | Executed Test / Command | Observed Result |
|---|---|---|---|
| REQ-01 | `composer/Sources/AgentPier/DesignSystem/Theme.swift` (Palette) | Scratch app, First Run, light | Light. Comparison with the frame by Mansour: NOT VERIFIED |
| REQ-02 | `Theme.Choice.apply`, `TerminalHost.swift`, `DiffPage.swift` | Scratch app, First Run only | Chat, terminal, menus, Settings, sign-in, launcher, Changes: NOT VERIFIED |
| REQ-03 | Same dark values as before | `swift run AgentPier --self-check` | Passed. Comparison by eye: NOT VERIFIED |
| REQ-04 | `SelfCheckLook.swift` | `swift run AgentPier --self-check` | Passed, except the dark muted text below |
| INV-5 | No installer or launcher script change | `swift build` | Passed |

Rulings:

- Light orange is `#AD4E2C`, not Figma's `#B4532F`: Figma's value is 4.28 to 1 on the sidebar.
- Figma has no light value for most account colours. They are darker forms of the dark ones.
- Dark muted text is below 4.5 to 1 on raised surfaces (4.46 and lower). REQ-03 keeps it.
- Faded tags and shortcut hints are opaque in the light look only.

## Review

Medium, one independent reviewer. Fixed: faded tags and shortcut hints below 4.5 to 1.

- Rejected: diff "+" sign contrast. The edit card is on the raised (white) surface.
- Left: a change of look reloads an open Changes diff, which goes back to the top.
- Not covered: contrast of the `pierre-light` syntax colours; a live change of look with terminals and Changes open.

## Done

- 2026-12-31: Mansour marked the story done. The NOT VERIFIED rows above record no hand check by Claude.
