---
title: "Images and files in a message"
ticket: 2
status: done
interactive: true
review: "medium"
baseline_revision: "c0b62174c61f3aa2628a619963303f4d04b18494"
---

# Images and files in a message: result

A message takes pasted images, files from the paperclip and dropped files, in new and running chats of Claude and Codex. `@` lists the files of the project.

"Live" means a scratch copy of the app with its own home folder, connected to the real Claude (Haiku) and Codex. A small library inside the test process sent the keys, clicks and drops, with a private clipboard. Drops used the lookup that macOS uses to find the target, not a real mouse. "Self-check" means `AgentPier --self-check`: passed on the final code.

## Verification & AC Proof

Paths are below `composer/Sources/AgentPier/`.

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| E04-REQ-08 | `Workspace/Attachments.swift:175`, `Composer/PromptEditor.swift:330` | Live: PNG data and image files pasted in Claude and Codex. Self-check: several images, text with an image, TIFF | Attached once, the text stays, nothing is sent. Text wins |
| E04-REQ-09 | `Workspace/Attachments.swift:212` | Live: paperclip, then Cancel | The file window opens in the project folder. After Cancel, message and cursor are as before. Choosing a file in the window: NOT VERIFIED |
| E04-REQ-10 | `Workspace/Attachments.swift:190`, `:353`, `Composer/PromptEditor.swift` | Live: drops on the text and beside it, with four chat tabs open; on the chat above the box; on a terminal tab | Attached to the tab in front only. The chat above and the terminal take nothing. The box shows a hint. The screenshot preview: NOT VERIFIED |
| E04-REQ-11 | `Workspace/Attachments.swift:272`, `:309` | Live: ×, long name, names after sending. Self-check: 20 files, same names, the same file twice | Only that one goes, and the file stays on the disk. Long names are shortened |
| E04-REQ-12 | `Workspace/Attachments.swift:53`, `Workspace/ClaudeChat.swift`, `Workspace/CodexChat.swift:500` | Live, both agents: PNG, HEIC, an image of 16.3 MB, a message while the agent works. Command-line probe, both agents: PNG, JPEG, GIF, WebP, image alone | Described correctly. The window took typing while the large image was sent. Exactly 20 MB: NOT VERIFIED in the app |
| E04-REQ-13 | `Workspace/Attachments.swift:253` | Live: `-dash ü "q" * 🦩.txt` from outside the project, both agents | Both read the right file. Claude did so when asked for it by name; in its first answer it skipped the file, although it had the path. PDF and folder: NOT VERIFIED live |
| E04-REQ-14 | `Workspace/Attachments.swift:32`, `Workspace/ClaudeChat.swift:240` | Live: missing file. Self-check: not readable, empty, not an image, over 20 MB, refused by the agent (also during a turn), copy fails, program missing, process does not start | The reason shows, nothing is sent, text and attachments stay |
| E04-REQ-15 | `Workspace/SessionStore.swift:264` | Live: `kill -9`, reopen, send to Claude; close and reopen a tab; file deleted. Self-check: older `drafts.json` | All attachments are back. A missing one is marked. The same forced quit with Codex: NOT VERIFIED |
| E04-REQ-16 | `Workspace/Attachments.swift:147` | Live: folder after sending and after ×, permissions. Self-check: leftovers, own files, project removed | The copy is gone; folder 0700, file 0600. Own files stay. A question about the image after a restart: NOT VERIFIED |
| E04-REQ-17 | `Workspace/ProjectFiles.swift:5`, `:76` | Live: `@fru`, `@my`. Self-check: ranking, upper and lower case, umlaut, e-mail address, `x@y`, keys, a cursor inside a path | Best match first. No list where there is no mention. Speed in the largest project: NOT VERIFIED |
| E04-REQ-18 | `Workspace/ProjectFiles.swift:41` | Live: `@fruit.txt` in Claude, `@"src/my notes.txt"` in Codex. Self-check: middle of a sentence | The agents read the files. Only the `@` part is replaced. The quoted form in Claude: read in a command-line probe |
| E04-REQ-19 | `Workspace/ProjectFiles.swift:97` | Self-check: ignored, new, deleted, without Git. Live: `node_modules/fruit.js` | Ignored and deleted files are not listed, new ones are |
| E04-REQ-20 | `Composer/ComposerModel.swift:86`, `Composer/ComposerView.swift` | Live: first message with image, file and mention, both agents. Self-check and live: program missing | Codex described all in its first answer, Claude all but the attached text file (see REQ-13). After a failed start, all is back. Change of account: NOT VERIFIED |
| Recall | `Workspace/SessionStore.swift` | Live and self-check | ↑ brings the text without the image |
| Restored chat | `Workspace/SessionHistory.swift:93` | Live (Claude), self-check (both) | Each message shows its attachments. Claude saves no names, so its images show as "Image" |
| Keyboard and VoiceOver | labels only | Live: labels "Attach files" and "Remove" with the name are in the accessibility tree | Use with VoiceOver or the Tab key: NOT VERIFIED |
| INV-1 | none | Live: searched `preferences.json` for words and file names of the messages | No match |
| INV-2 | `Workspace/Attachments.swift:253` | Reading the code: only images are opened | A file from an account's folder: NOT VERIFIED |
| INV-3 | none | Reading the code: no write to agent settings | Comparison before and after: NOT VERIFIED |
| INV-4 | `Workspace/SessionStore.swift:264` | Self-check: unsent images are saved | Forced quit while the agent works: NOT VERIFIED |
| INV-5 | `Composer/ComposerView.swift:54` | `./install.sh --yes --home "$(mktemp -d)"` and `./composer/scripts/build.sh --no-install`: exit 0. Live: launcher with `--agent codex`, debug build | No paperclip, no file list, no image pasted. A dropped folder is selected |
| INV-6 | none | None: this Mac has no second Codex account | NOT VERIFIED |
| INV-7 | none | Live: restored tabs with attachments, 62 seconds | No chat started |
| OKR-1 | none | Mansour's daily tally | NOT VERIFIED |

Accepted: 2026-12-27 — Mansour tried the installed version (`ce7279b`), reported "it works" and asked to mark the story as done. They did not say which cases they tried, so the items marked NOT VERIFIED stay open.

## Found while building

- Codex 0.180.0 did not load a HEIC image; it converted it with shell commands. This differs from the note in the ticket. AgentPier now sends a JPEG copy.
- Claude answers all messages that were sent during a turn in one following turn. Checked with two images.

## Rulings

- Ruling: HEIC goes to both agents as a JPEG copy - Codex cannot open HEIC - a small loss of quality.
- Ruling: PNG, JPEG, GIF, WebP and HEIC count as images, all others go as a path - the agents take no others - a TIFF or SVG must be read by the agent's tools.
- Ruling: every file copied in Finder is attached by ⌘V, not only images - the path was not pasted before either - none known.
- Ruling: a space ends a mention - otherwise the list would stay open in normal text - a name with a space is found by its first word.
- Ruling: a file from Mail or Photos that is not an image stays in the temporary folder - the agent still has to read it after sending - macOS may delete it before an old unsent message is sent.
- Ruling: if Claude's program is missing, the tab is a new chat again - text and attachments stay usable - this also applies to messages without attachments.
- Ruling: in a running chat the paperclip is left of the text - the box there has one row, the frame shows the new chat's - a frame could move it.

Not drawn in Figma: the mark for a missing file, the hint while dropping, and the names in a sent message.

## Review

Medium, two independent reviewers. They found nine problems; all were confirmed and fixed. The fixes were tested, but not reviewed again.

- Fixed, high: with several tabs open, a dropped file went to a hidden tab or was refused. Reproduced on the old build.
- Fixed, high: the launcher's box would have refused a dropped folder.
- Fixed, medium: an image that was refused during a turn was lost.
- Fixed, medium: the open file list took keys from the terminal panel.
- Fixed, medium: a choice with the cursor inside a path left the rest of the path.
- Fixed, low: a message was lost if Claude's process did not start; text typed during a failed start was hidden; a dropped image left a temporary file; names in sent messages were too wide.
- Changed: the reviewer wanted to keep other dropped files in AgentPier's own folder. They would be deleted at sending, before the agent reads them.
