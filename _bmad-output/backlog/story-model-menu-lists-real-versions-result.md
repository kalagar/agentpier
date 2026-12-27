---
title: "The model menu lists the real versions"
ticket: 8
status: done
interactive: true
review: "medium"
baseline_revision: "d3c98862a97ebd52a3b0e8151a598d597283b4ce"
---

# The model menu lists the real versions: result

The model menu shows the versions that Claude Code reports. A picked version is saved by its exact name and used for all new chats of that account.

"Stub run" means the app's own code in a debug copy with its own home folder, two Claude accounts and a stub in place of `claude` that logs how it is started. Key events went to the real menu view in a hidden window. "Self-check" means `AgentPier --self-check`: passed on the final code.

## Verification & AC Proof

Paths are below `composer/Sources/AgentPier/`.

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| REQ-01 | `Providers/ClaudeProvider.swift:15` | Final code with the real Claude Code 2.1.358, both accounts | 15 models each, marked live. Compared with `/model` by eye: NOT VERIFIED |
| REQ-02 | `Providers/ClaudeProvider.swift:41` | Self-check; same real run; image of the menu | Opus 5.6, Sonnet 5.6, Fable 5.2, Haiku 5.5 |
| REQ-03 | `Pickers/ModelPicker.swift:93` | Stub run: arrow keys and Return | "Older versions" opens, Opus 5.5 is chosen. With the mouse: NOT VERIFIED |
| REQ-04 | `Providers/ModelCatalog.swift:54` | Stub run; real CLI with `claude-opus-5-5` and `claude-opus-5-6` | Started with `--model claude-opus-5-5`. The real CLI ran exactly these versions. A real chat in the app: NOT VERIFIED |
| REQ-05 | `Composer/ComposerModel.swift:278` | Stub run with different lists | Each account shows its own list |
| REQ-06 | `Providers/ClaudeProvider.swift:100` | Stub log | One `initialize` request, no user message |
| REQ-07 | `Composer/ComposerModel.swift:290`, `Terminal/TerminalComposer.swift` | Stub run without an answer, window menu and `--cli` | The saved list with "may be outdated"; a chat can start |
| REQ-08 | `Providers/ClaudeProvider.swift:29` | The same without a saved list | "Opus", "Sonnet", "Fable", "Haiku" without a version |
| REQ-09 | `Preferences/PreferencesStore.swift:35` | Self-check; stub run: pick 5.5 in A, new chat in B, pick 5.6 in B, new chat in A | 5.5, then 5.6. Saved when picked, without a message. After a restart: only through the saved file |
| REQ-10 | `Providers/ModelCatalog.swift:54` | Self-check; stub run where Opus 5.7 appears | 5.6 stays selected, 5.7 is in the menu |
| REQ-11 | `Preferences/PreferencesStore.swift:46` | Stub run: an open tab and a saved conversation with 5.5, after 5.6 was picked | Both run `claude-opus-5-5`; the choice for new chats stays 5.6 |
| REQ-12 | `Preferences/PreferencesStore.swift:111` | Self-check; stub run with a saved `opus` | Saved as `claude-opus-5-6` after the first live list |
| INV-2 | none | Reading the code | No token, Keychain item or `.claude.json` is opened by AgentPier |
| INV-3 | none | Checksums before and after: both Claude `settings.json` over all checks, Codex `config.toml` around the model request | Unchanged. Over all checks, Codex's file did change once, while the ChatGPT app and `codex app-server` were running; the cause was not found |
| INV-5 | `Terminal/TerminalComposer.swift` | `./install.sh --yes --home "$(mktemp -d)"`, `./composer/scripts/build.sh --no-install`, `--cli` with the stub | Exit 0; a model can be chosen. The launcher window from cmux: NOT VERIFIED |
| INV-6 | `Composer/ComposerModel.swift:290` | Stub log | Each list was read with that account's own folder |

Accepted: 2026-12-27 — Mansour confirmed that it works. The rows marked NOT VERIFIED were not confirmed one by one.

## Rulings

- Ruling: a start does not change the choice, only a pick does - an old tab may start with an older version - none known.
- Ruling: `agentpier --cli --model X` counts for that start only - it is an option, not a pick - a script that relied on it being remembered must pass it each time.
- Ruling: an effort left over from a project is dropped if the version does not have it - otherwise the new chat is blocked - the effort must be chosen again.

## Known limit

- A conversation started by an older AgentPier with only "opus" still continues with the latest Opus. Its version was not saved in the tab.

## Review

Medium, one independent reviewer. Five findings; all were confirmed and fixed. The fixes were tested, but not reviewed again.

- Fixed, medium: `--cli` could start a version with an effort it does not have.
- Fixed, low: a new chat could be blocked by such an effort until the list arrived.
- Fixed, low: rows changed places when the first list arrived while the menu was open.
- Fixed, low: `--cli` showed an old list without saying so.
- Fixed, low: two sentences on the website were out of date.
