---
id: 1
type: story
title: "Answers read like a document"
parent: epic-readable-transcript
covers: ["E05-REQ-01", "E05-REQ-02", "E05-REQ-03", "E05-REQ-04", "E05-REQ-05", "E05-REQ-06", "E05-REQ-07", "E05-REQ-08", "E05-REQ-09", "E05-REQ-10", "E05-REQ-11"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-5"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-readable-transcript/epic-readable-transcript.md"]
after: []
refined: true
hitl: false
risk: medium
---

# Answers read like a document

## Description

Answers from Claude and Codex appear in the chat as formatted text, so Mansour reads long ones without another app. Today headings, lists and tables show as raw Markdown, and long code is cut.

- **Text:** headings, quotes, lists, checked steps, tables, links and inline code are formatted, as drawn in Figma.
- **Code:** a block has a bar with the language name and a Copy button. All of the code shows, however long it is.
- **Colours:** Swift, TypeScript, JavaScript, Python, shell and JSON code is coloured. Other languages show in one colour.
- **While writing:** the text is formatted as it arrives, and typing stays smooth.
- **Links:** only web links (`http`, `https`) can be clicked. Other links show as normal text.
- **Images:** an image in an answer shows as a link with its description. Nothing loads until Mansour clicks it.

## Requirements

- **E05-REQ-01 (OKR-1) — Text structure:** AgentPier shall show headings, paragraphs, quotes, bold, italic, links and inline code as formatted text.
- **E05-REQ-02 — Lists:** AgentPier shall show bulleted, numbered and nested lists.
- **E05-REQ-03 — Checked steps:** AgentPier shall show a task list with a mark for each done and open step.
- **E05-REQ-04 — Tables:** AgentPier shall show a Markdown table with aligned columns and a header row.
- **E05-REQ-05 — Wide content:** IF a table or code line is wider than the chat, THEN AgentPier shall let that block scroll sideways.
- **E05-REQ-06 — Code blocks:** AgentPier shall show a code block with its language name, a Copy button and coloured syntax.
- **E05-REQ-07 — Copy code:** WHEN Mansour clicks Copy, AgentPier shall put the full code of that block on the clipboard.
- **E05-REQ-08 — While it is written:** WHILE an answer is being written, AgentPier shall show the part received so far as formatted text.
- **E05-REQ-09 — Links:** WHEN Mansour clicks a web link, AgentPier shall open it in the default browser.
- **E05-REQ-10 — No remote images:** AgentPier shall not load images that an answer links to.
- **E05-REQ-11 — Unknown Markdown:** IF part of an answer cannot be formatted, THEN AgentPier shall show that part as plain text.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-5` (Launcher keeps working)
- Must not change: Mansour's own messages show as typed.
- Must not change: Text can be selected and copied across neighbouring paragraphs.
- Must not change: Tool cards and their output; they belong to "See what changed and what ran".
- A plan that Claude asks to approve uses the same formatting as an answer.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E05-REQ-01 | An answer with three heading levels, two paragraphs, a quote, bold, italic, a link and inline code | Each looks different from normal text, no Markdown signs show, and inline code sits on a grey chip as in Figma | By hand in the app |
| E05-REQ-01 | The same answer as text | The parser returns each part with its right kind, in the right order | Self-check |
| E05-REQ-02 | A bulleted list, a numbered list that starts at 3, and a list nested three levels deep | Bullets and numbers show, numbering starts at 3, and each level is indented further | Self-check; look by hand |
| E05-REQ-03 | A numbered list with `[x]` on two items and `[ ]` on one | Two green check marks and one empty circle show beside the numbers, and the open step is grey, as in Figma | Self-check; look by hand |
| E05-REQ-04 | A table with left, centred and right-aligned columns, and bold text and code in its cells | The header row, lines and frame match Figma; columns align as written; cell text is formatted | Self-check; look by hand |
| E05-REQ-04 | A table row with fewer cells than the header | The table shows, and the missing cells are empty | Self-check |
| E05-REQ-05 | A table with 12 columns and a code line of 300 characters, in a narrow window | Each block scrolls sideways by itself; the chat does not, and code lines do not wrap | By hand in the app |
| E05-REQ-06 | A TypeScript code block | The bar shows "TypeScript" and Copy; keywords, strings, numbers and function names have their own colours, as in Figma | By hand in the app |
| E05-REQ-06 | A code block without a language, and one in a language AgentPier does not colour | Both show the code in one colour with Copy; the first has no language name, the second shows the name as written | Self-check; look by hand |
| E05-REQ-06 | A code block of 10,000 characters | All of it shows; nothing is cut | By hand in the app |
| E05-REQ-07 | Click Copy on that long block, then paste into a text editor | The pasted text equals the code: indentation kept, no language name, no fence | By hand in the app |
| E05-REQ-07 | Two code blocks in one answer; click Copy on the second | Only the second block is on the clipboard | By hand in the app |
| E05-REQ-08 | Cut an answer with a list, a table and a code block after every character, and parse each part | Every part gives a result without a crash, no received word is missing, and an unclosed code block already counts as code | Self-check |
| E05-REQ-08 | Ask for a very long answer, and type a message while it is written | Formatted text grows, finished blocks stay in place, and letters appear as fast as in an idle chat | By hand in the app |
| E05-REQ-08 | Press Stop in the middle of a code block | The part received so far stays, shown as code | By hand in the app |
| E05-REQ-09 | Click an `https` link and a bare web address | Each opens in the default browser | By hand in the app |
| E05-REQ-09, other links | Links to `file:///etc/hosts`, `ssh://example.com` and `src/app.ts` | Each shows as normal text; clicking does nothing | Self-check; click by hand |
| E05-REQ-10 | An answer with `![chart](http://localhost:8099/x.png)` while `python3 -m http.server 8099` runs | "chart" shows as a link, and the server logs no request until it is clicked | By hand in the app |
| E05-REQ-11 | An answer with raw HTML, a footnote and an unclosed `**` | Their text shows as written, and the rest of the answer is formatted | Self-check |
| Both agents | Ask Claude and Codex for the same table, list and code block | Both look the same | By hand in the app |
| Light and dark | Look at one answer with every kind of block in both appearances | All text and code colours are readable in both | By hand in the app |
| INV-1 | Send a message with a made-up word, get an answer that repeats it, copy its code, quit, then run `grep -r <word> ~/.config/session-composer/` | No match | By hand |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent claude` | The installer finishes and the launcher window of the new build opens | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added.

Verify: Ask Claude and Codex for a comparison with a table, a nested list and a code block. Read it while it is written, then copy the code.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-readable-transcript/epic-readable-transcript.md, section Requirements
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-1740 (04 Codex Conversation & Terminal: heading, table, code block)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-986 (01 Main Workspace: lists, inline code)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-494 (02 Main Workspace, light)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-2364 (06 Restored Session: checked steps)
- research — _bmad-output/initiative-desktop-app/research-desktop-ux.md, section Technology

## Notes

- Decision: 2026-12-26 — Only web links can be clicked. A link to a file or another app does nothing, because an answer may contain text from outside sources.
- Decision: 2026-12-26 — Table text has one colour. Figma draws "High" in red and "Medium" in yellow, but Markdown carries no colours.
- Decision: 2026-12-26 — The coloured languages are Swift, TypeScript, JavaScript, Python, shell and JSON.
- Checked: macOS's own Markdown reader (macOS 27) returned headings, nested lists, table alignment, images, links and an unclosed code block correctly in a short trial. It leaves `[x]` and `[ ]` as text, so checked steps need their own handling. No Markdown package is needed.
- Risk to check early: the speed of very long answers while they are written. Today the whole answer is read again for each new piece.
- Figma draws no quote, image link, nested list or "copied" sign. Ask Mansour before adding a new visual element for one.
