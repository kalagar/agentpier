# AgentPier → desktop-class app: research brief

2026-12-26. Checked against Claude Code 2.1.358, codex-cli 0.180.0, macOS 27.3, Swift 6.4.

## Verdict

Stay native Swift and keep this codebase. The gap is **not** UI technology, it is
**session data**: nothing is persisted, sessions are a flat in-memory list, and the Codex
backend uses the weakest interface Codex offers. Fix that and most "desktop feel" follows.

## What exists today

| Area | State | Gap |
|---|---|---|
| Claude chat | `claude -p` stream-json, approvals, questions, plan text | No resume, no suggestions, no thinking, no model switch mid-session |
| Codex chat | `codex exec --json`, one process per turn | No approvals, no text streaming, no history |
| Sidebar | Flat list of live sessions | No projects, no tabs, gone on quit |
| Input | Plain `TextField` | No ghost text, image paste, `@file`, prompt recall |
| Markdown | Hand-rolled ``` splitter | No tables, lists, highlighting; reparses on every delta |
| Side panel | One shell per project | No diff, no file view |
| Tests | None | Protocol parsing is the fragile part |

## The features you named

| Want | How | Confidence |
|---|---|---|
| Suggested reply in the input (Claude) | `--prompt-suggestions` → `prompt_suggestion` message after a turn. Show as grey text, Tab accepts | High. Flag and message documented |
| Suggested reply (Codex) | `thread/prediction/updated` in app-server | Low. In the schema, trigger unverified |
| History | Claude: `~/.claude*/projects/<folder>/*.jsonl`. Codex: `thread/list` + `thread/resume` | High for Codex. Claude's file format is internal and can change |
| Project folders | Group sidebar by folder, across all four accounts | High |
| Tabs per project | Own tab bar; each tab = one session or terminal; restore on launch | High |
| Slash commands | Already done | Done |

Suggestion limits: skipped on a cold prompt cache, after errors, in plan mode, near your
usage limit, and sometimes on the first turn. Each one is a small request that counts
against your plan.

## Target layout

```
┌──────────────┬───────────────────────────────────┬──────────────┐
│ PROJECTS     │ [fix login •] [refactor] [zsh] +  │ Changes      │
│ ▾ agentpier  ├───────────────────────────────────┤ Terminal     │
│    open tabs │ transcript                        │ Files        │
│    history   │   tool cards · diffs · approvals  │              │
│ ▸ subtrack   ├───────────────────────────────────┤              │
│ ▸ homlab     │ Ask…  (grey suggestion, ⇥)        │              │
│ Search ⌘K    │ account · model · effort · context│              │
└──────────────┴───────────────────────────────────┴──────────────┘
```

## Technology

| Choice | Recommendation | Why |
|---|---|---|
| UI | SwiftUI + AppKit where needed | Already there; `NavigationSplitView` + inspector cover the shell |
| Input | Reuse your `NSTextView` `PromptEditor` in chat | Ghost text and image paste need it |
| Markdown | [Textual](https://github.com/gonzalezreal/textual) (MIT, macOS 15) | Successor to MarkdownUI. Test streaming speed first; fallback [SwiftStreamingMarkdown](https://github.com/microsoft/SwiftStreamingMarkdown) |
| Claude backend | Keep stream-json, add flags and control requests | No Node sidecar needed |
| Codex backend | Move to `codex app-server` (JSON-RPC over stdio) | Streaming, approvals, history, steer, model list. Marked experimental |
| ACP | Skip | Adds Node adapters for what you get directly |
| Terminal | Keep SwiftTerm | Works |
| Storage | JSON for tabs and window state; transcripts stay with the CLIs | No database; respects "no prompt text in preferences" |
| Diff | `git diff` + own view | Small, no dependency |

## Slices, in order

1. **Projects, tabs, restore.** The shell everything else sits in.
2. **Codex on app-server.** Approvals and streaming parity with Claude.
3. **History and resume.** Claude `--resume`, Codex `thread/list`.
4. **Input.** Suggestions, ↑ recall, image paste, `@file`.
5. **Transcript quality.** Markdown, diffs, thinking, context meter.
6. **Changes panel, notifications, ⌘K, worktrees.**

## Limits and risks

- **No full parity.** Cloud sessions, connectors UI, computer use, built-in browser preview
  and voice mode belong to the official apps. Out of scope.
- **Billing.** Third-party reports conflict on whether `claude -p` stays inside
  subscription limits. Check Anthropic's help centre. Terminal tabs are the fallback.
- **CLI drift.** Both protocols move fast. Add parser tests with recorded lines.
- **Memory.** Every session view stays alive today; many tabs need to drop hidden views.

## Build or adopt?

Worth 30 minutes before building:

| App | Note |
|---|---|
| [Clarc](https://github.com/ttnear/Clarc) | SwiftUI, Claude only, projects + history |
| [omux](https://github.com/onurozcan/omux) | MIT, SwiftTerm, many Claude/Codex sessions, terminal-based |
| [RxCode](https://github.com/rxtech-lab/rxcode) | SwiftUI, Claude + Codex + ACP, macOS 26 |

Claude and Codex also ship their own desktop apps. AgentPier's edge: **both agents, several
accounts, one native window, your workflow.** Read license terms before copying code.

## Decisions for you

1. Which comes first: daily-driver comfort (tabs, history) or suggestions?
2. ~~Claude, Codex, or equal?~~ **Equal** (decided 2026-12-26).
3. ~~What can a tab be?~~ **Agent session or terminal** (decided 2026-12-26). Files not included.
4. Keep the cmux/ZenTerm installers, or make this app the product?
5. What would make you stop using the official app? That is the success measure.

## Sources

- [Agent SDK reference](https://code.claude.com/docs/en/agent-sdk/typescript),
  [sessions](https://code.claude.com/docs/en/agent-sdk/sessions),
  [interactive mode](https://code.claude.com/docs/en/interactive-mode)
- Local: `claude --help`, `codex app-server generate-json-schema`
- [Codex app features](https://developers.openai.com/codex/app/features)
- [Claude desktop redesign, third-party write-up](https://aicatchup.com/news/claude-code-desktop-redesign)
- Billing: [Zed](https://zed.dev/blog/anthropic-subscription-changes),
  [Startup Fortune](https://startupfortune.com/anthropic-quietly-separates-claude-agent-sdk-usage-from-subscription-limits/)
