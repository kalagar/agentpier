---
title: "One chat sends a prompt to the chat beside it and gets the reply"
ticket: 25
status: done
interactive: true
baseline_revision: "9fe762a"
---

## Verification

Commands, run in `composer/` after the last code edit: `swift build`, `swift run AgentPier --self-check` ("Self-check passed.").

- Self-check `checkPairs`: pairing, tab order, closing one half, saved pairs, the sender marking.
- A rendered picture showed the grouped tab, both panes and a waiting prompt.
- A real Copilot session called the send tool, with no permission card. The other pane was a stand-in.
- NOT VERIFIED: a full prompt and reply between two live chats, any pairing; Claude and Codex calling the tool; the split menu, clicks and Return or Esc on the card by hand; restart with a pair.

## Review

No independent review was run.

## Known gaps

- A Codex chat reopened after a restart may not have the send tool: `thread/resume` takes no tools.
- A chat that starts with a prompt from the other one is titled with its "[Prompt from …]" line.
- The split button on a single chat sits in the chat's top right corner, which Figma does not draw.

## Closing

Marked done by Mansour on 2026-12-31. The checks listed as not verified have no record.
