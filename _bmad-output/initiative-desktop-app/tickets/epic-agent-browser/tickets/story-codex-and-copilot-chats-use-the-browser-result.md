---
title: "Codex and Copilot chats use the browser"
ticket: 3
status: built
interactive: true
review: "medium"
baseline_revision: "91eaf05"
---

# Codex and Copilot chats use the browser: result

Codex and Copilot chats now have the five browser tools, in their own browser tab, as a Claude chat does.

- Codex gets them as dynamic tools when a conversation starts (`CodexChat.startThread`).
- Copilot gets them from a small MCP server inside the app (`BrowserServer.swift`), one per chat,
  on 127.0.0.1 with a token of its own, named in `session/new` and `session/load`.
- Codex asks unless the running turn has Full access. Copilot asks unless it has Allow All.

## Checked first: Copilot accepts a tool

Copilot CLI 1.0.129 takes an HTTP MCP server in `session/new` and called its tool. Two findings
shaped the cards:

- Copilot gives up on a tool call after a few minutes (between a few seconds and 200 s; the limit
  itself was not measured). So in Manual the card answers Copilot's own permission request, which
  has no such limit.
- Copilot sends no permission request under Allow All.

## Verification & AC Proof

"Live" is a real Codex CLI 0.180.0 and Copilot CLI 1.0.129 chat on a local demo form, driven by a
temporary harness that used the app's `CodexChat`, `ACPChat` and `AgentBrowser` and was removed
afterwards. The harness answered the cards; nobody clicked in the app's window.

| ID | Check | Observed result |
| --- | --- | --- |
| Verify line | Live | Both filled the form and reported "Thanks, Ada. Code 1001" |
| E08-REQ-14, Ask for approval | Live, self-check | A card before each call; the form was sent |
| E08-REQ-14, Full access | Live, self-check | The form was sent without a card |
| E08-REQ-15, Manual | Live, self-check | A card before each call; the form was sent |
| E08-REQ-15, Allow All | Live, self-check | The form was sent without a card |
| E08-REQ-15, Assisted | Live | A card before each call |
| Deny a card | Live, self-check | The page still read "Not sent". Codex said it was declined; Copilot ends its turn with "Operation cancelled by user" |
| Password value | Live, self-check | In no answer |
| INV-2, INV-3 | SHA-1 before and after | `~/.codex/config.toml`, `~/.copilot/config.json`, `~/.copilot/mcp-config.json` and `~/.claude/settings.json` unchanged |
| INV-6 | Live, both chats at once, both ways round | Each read only its own tab |
| Picture, page not open | Live | Both named the green box; a read before an open was refused |
| Resumed conversation | Live | Codex and Copilot still had the browser |

## Checks

- `swift build`: passed.
- `swift run AgentPier --self-check`: passed.
- `./install.sh --yes --home "$(mktemp -d)"`: exit 0.
- Not verified: the cards in the app's window and a run of `scripts/scratch-app.sh` (its own home
  folder has no Codex or Copilot sign-in); in Assisted, a call that Copilot's reviewer allows by
  itself (it asked for every call here; the self-check covers AgentPier's own card for that).

## Rulings

- AgentPier's browser cards for Codex and Copilot offer no "Always allow", which would end the asking
  that the story wants.
- In Assisted, if Copilot lets a call through by itself, AgentPier shows its own card. That card is
  open only as long as Copilot waits for the call.
- A Codex chat that started before this story gets no browser (decision 2026-12-31).
- Side chats and Gemini chats get no browser.

## Review

Medium: one fresh reviewer. Three findings, all fixed; `swift build` and the self-check passed after the fixes,
the live runs were made before them.

- A shell command titled like a browser tool could get the browser card (self-check covers it).
- A late Codex browser result could reach a new Codex process.
- A Codex subagent still at an earlier level could act without a card after a switch to Full access.
