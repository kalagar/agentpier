---
title: "Work with Gemini in a tab"
ticket: 17
status: done
---

# Work with Gemini in a tab: result

Built on 2026-12-31, on branch `story-17-gemini-tab`.

## Checked

- `cd composer && swift run AgentPier --self-check` passed. New cases: no inherited Google key or credential, the four modes, a refused message keeps its text, the three sign-in states.
- `./install.sh --yes --home "$(mktemp -d)"`: the cmux Gemini button runs `agy`.
- One real turn with `agy` 1.6.7 over ACP, outside the app: a command asked first, Deny stopped it, no file was made. Loading that conversation replayed the message and the tool.

## Not checked

Marked done by Mansour on 2026-12-31. In the app, Mansour confirmed only that Gemini and its icon look right.

- No record here of the "By hand" rows: sign out and sign in, Allow, Stop, restart, and model and level.

## Found

- `agy acp` reports the account's plan as "Antigravity Starter Quota" (`free-tier`), not Google AI Pro.
- Opening the model list starts an empty conversation in `agy`, as it does for Copilot.

## Change after review: Gemini icon

The mark is now the four-colour spark from the Gemini app's own icon, not tinted by the account colour.
Checked: rendered on the dark and light window colours; build and self-check pass.
