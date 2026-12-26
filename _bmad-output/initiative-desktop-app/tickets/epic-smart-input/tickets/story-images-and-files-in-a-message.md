---
id: 2
type: story
title: "Images and files in a message"
parent: epic-smart-input
covers: ["E04-REQ-08", "E04-REQ-09", "E04-REQ-10", "E04-REQ-11", "E04-REQ-12", "E04-REQ-13", "E04-REQ-14", "E04-REQ-15", "E04-REQ-16", "E04-REQ-17", "E04-REQ-18", "E04-REQ-19", "E04-REQ-20"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-2", "INV-3", "INV-4", "INV-5", "INV-6", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-smart-input/epic-smart-input.md"]
after: [1]
refined: true
hitl: false
risk: medium
---

# Images and files in a message

## Description

Mansour adds screenshots and files to a message, in Claude and Codex tabs alike, also in the first message of a chat.

- **Adding:** paste an image, click the paperclip, or drop files on the message box. Each shows by name with an × to remove it.
- **Images** go to the agent as images. For any other file or folder the agent gets the path and reads it itself.
- **@ and part of a name** lists files of the project. Choosing one puts its path in the text. Files that Git ignores are left out.
- **Unsent attachments come back** after a restart, a crash or ⇧⌘T, like unsent text.
- **Pasted images** are kept as a copy only until the message is sent or the image is removed.
- **If something cannot be attached or sent,** the reason shows and the message stays.

## Requirements

- **E04-REQ-08 — Paste an image:** WHEN Mansour pastes an image, AgentPier shall attach it to the unsent message.
- **E04-REQ-09 — Attach a file:** WHEN Mansour clicks the paperclip, AgentPier shall let them choose files to attach.
- **E04-REQ-10 — Drop a file:** WHEN Mansour drops files on the message box, AgentPier shall attach them.
- **E04-REQ-11 — Show and remove:** The message box shall show each attachment by name with a button that removes it.
- **E04-REQ-12 — Send images:** WHEN Mansour sends a message, AgentPier shall send its images to the agent of that tab.
- **E04-REQ-13 — Other files:** WHEN Mansour attaches a file that is not an image, AgentPier shall send its path to the agent.
- **E04-REQ-14 — Cannot attach:** IF a file cannot be attached, THEN AgentPier shall show the reason and keep the unsent message.
- **E04-REQ-15 — Attachments come back:** WHEN AgentPier opens, AgentPier shall restore the attachments of each unsent message.
- **E04-REQ-16 — Delete after sending:** WHEN a message with a pasted image was sent, AgentPier shall delete its own copy of that image.
- **E04-REQ-17 — Mention a file:** WHEN Mansour types @ and part of a name, AgentPier shall list matching files of the project.
- **E04-REQ-18 — Insert the mention:** WHEN Mansour chooses a file from the list, AgentPier shall insert its path in the message.
- **E04-REQ-19 — Ignored files:** The file list shall leave out files that Git ignores.
- **E04-REQ-20 — First message too:** Images, files and mentions shall also work in the message that starts an agent.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-4` (Close is safe), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: pasting text, the command menu, and ↑ and ↓ from "Less typing in every chat".
- Must not change: Mansour's own files. AgentPier deletes only its own copies.
- Out: pictures shown inside the chat, and attachments in the cmux launcher.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E04-REQ-08 | Take a screenshot to the clipboard and press ⌘V in a Claude and in a Codex tab | It is attached, the text stays as it was, and nothing is sent | By hand in the app |
| E04-REQ-08, several | Paste three images one after the other | Three attachments with different names | By hand in the app |
| E04-REQ-08, from other apps | Copy an image in a browser, in Preview, and an image file in Finder, and paste each | Each is attached once | By hand in the app |
| E04-REQ-08, text wins | Paste text from a web page, from a table and from a code editor | Plain text as today, without an image | By hand in the app |
| E04-REQ-09 | Click the paperclip and choose an image and a text file | The Mac's file window opens in the project folder; both files are attached | By hand in the app |
| E04-REQ-09, cancel | Open the file window and cancel | The message and its attachments are unchanged, and the cursor is back in the text | By hand in the app |
| E04-REQ-10 | Drop an image and a text file on the message box | The box shows that it takes them; both are attached | By hand in the app |
| E04-REQ-10, beside it | Drop a file on the chat above the box, and on a terminal tab | Nothing is attached. The terminal does what it does today | By hand in the app |
| E04-REQ-10, from the screenshot preview | Drop the small preview that appears after taking a screenshot | It is attached, and stays usable after the preview is gone | By hand in the app |
| E04-REQ-11 | Compare the message box with the frame | Each attachment shows above the text with an icon, its name and × | By hand in the app |
| E04-REQ-11, remove | Click × on the second of three attachments | Only this one is gone. The file itself is still on the disk | By hand in the app |
| E04-REQ-11, many and long names | Attach 20 files, some with very long names | They wrap or scroll, names are shortened, and text and send button stay reachable | By hand in the app |
| E04-REQ-11, same name | Attach two different files with the same name, and one file twice | Both files show and can be told apart; the repeated one shows once | Self-check, and by hand |
| E04-REQ-11, after sending | Send a message with an image and a file | The box is empty. The message in the chat shows both names | By hand in the app |
| E04-REQ-12 | Attach a screenshot, ask what it shows, in a Claude and in a Codex tab | Each agent describes it correctly | By hand in the app |
| E04-REQ-12, image alone | Send an image without text | It is sent, and the agent answers about it | By hand in the app |
| E04-REQ-12, kinds | Send a PNG, JPEG, GIF, WebP and HEIC image to each agent | Each agent describes all five | By hand in the app |
| E04-REQ-12, large | Send an image of 20 MB to each agent, and type while it is sent | Both answer, and typing never waits | By hand in the app |
| E04-REQ-12, while working | Send a message with an image while the agent works | It is taken as a message without an image is at that time | By hand in the app |
| E04-REQ-12, right tab | Attach different images in two tabs of different accounts and send both | Each agent describes its own image | By hand in the app |
| E04-REQ-13 | Attach a text file and a PDF, ask what they say, in a Claude and in a Codex tab | The agent gets the full path of each and reads it itself | By hand in the app |
| E04-REQ-13, outside the project | Attach a file from the desktop | The agent may ask for permission to read it, as it does in a terminal. After Allow it reads it | By hand in the app |
| E04-REQ-13, difficult names | A name with spaces, an umlaut, a quote, a star and an emoji, and one that starts with a dash | The agent opens the right file | Self-check, and by hand |
| E04-REQ-13, folder | Attach a folder | The agent gets its path like that of a file | By hand in the app |
| E04-REQ-14, not there | Attach a file, delete it in Finder, then send | The reason and the name show, nothing is sent, and text and the other attachments stay | By hand in the app |
| E04-REQ-14, not readable | Attach a file without read permission, an empty image, and a text file renamed to .png | Each gives its reason; the message stays as it was | Self-check, and by hand |
| E04-REQ-14, too large | Attach an image of more than 20 MB | The reason names the limit; the message stays | Self-check |
| E04-REQ-14, agent refuses | The agent returns an error for a message with an image | The error shows in the chat, and text and image are back in the box | Self-check |
| E04-REQ-14, copy fails | Paste an image while AgentPier's folder cannot be written | The reason shows, and the text stays | Self-check |
| E04-REQ-15 | Write a text, paste an image, attach a file, force AgentPier to quit two seconds later, reopen and send | Text and both attachments are back, and the agent describes both | By hand in the app |
| E04-REQ-15, no text | Do the same with an image and no text, also on a new tab | The image is back | By hand in the app |
| E04-REQ-15, closed tab | Close a tab with an unsent image and press ⇧⌘T | Text and image are back | By hand in the app |
| E04-REQ-15, file gone | Delete an attached file while AgentPier is closed | The attachment is back and marked as missing; sending gives the reason | By hand in the app |
| E04-REQ-15, older version | Open unsent texts that the version before this change saved | They come back as before | Self-check |
| E04-REQ-16 | Paste an image and send it, then look in AgentPier's folder | Its copy is gone, and the agent can still answer questions about the image, also after a restart | By hand in the app |
| E04-REQ-16, removed or given up | Paste an image and click ×; paste one, close the tab and quit; remove a project with an unsent image | No copy is left in the folder | Self-check, and by hand |
| E04-REQ-16, left over | Force AgentPier to quit right after sending, then reopen | Copies that no unsent message uses are deleted, and no other file | Self-check |
| E04-REQ-16, own files | Attach an image with the paperclip and send it | Mansour's own file is still there | By hand in the app |
| E04-REQ-16, private | Look at the folder and the copies of pasted images | Only Mansour's user can read them | By hand |
| E04-REQ-17 | Type `@` and part of a file name, at the start and in the middle of a message | The list of the frame opens with matching project files, the best match first | By hand in the app |
| E04-REQ-17, matching | Search by name, by folder, in upper and lower case, with an umlaut and with a part that nothing contains | Matches in name or path show; without a match the list closes | Self-check |
| E04-REQ-17, not a mention | Type an e-mail address and a decorator such as `x@y` | No list opens | Self-check |
| E04-REQ-17, large project | Type `@` in the largest project on this Mac | The list shows without a visible wait, and typing never stops | By hand in the app |
| E04-REQ-17, new file | Let the agent create a file, then search for it | It is found | By hand in the app |
| E04-REQ-17, keys | Use ↑, ↓, Return, Tab and Esc in the list | The same as in the command menu. Return does not send, and Esc closes only the list | By hand in the app |
| E04-REQ-18 | Choose a file and ask what it says, in a Claude and in a Codex tab | The path from the project folder is in the text with `@` and a space after it, and the agent reads the file | By hand in the app |
| E04-REQ-18, spaces | Choose a file with a space in its name | The path is in quotes, and both agents read the file | By hand in the app |
| E04-REQ-18, rest of the text | Choose a file in the middle of a sentence | Only the `@` part is replaced, and the cursor is behind the path | By hand in the app |
| E04-REQ-19 | Search for a file in an ignored folder such as `node_modules`, and for a new file that is not yet in Git | The first is not listed, the second is | Self-check, and by hand |
| E04-REQ-19, no Git | Search in a project that is not under Git | Files show; hidden ones and `.git` do not | Self-check |
| E04-REQ-19, deleted | Delete a file that Git still knows, then search for it | It is not listed | Self-check |
| E04-REQ-20 | On a new tab attach an image and a file, mention one with `@`, and start a Claude and a Codex chat | The agent describes all three in its first answer | By hand in the app |
| E04-REQ-20, other account | Attach an image on a new tab, then change from Claude to Codex | The image stays, and Codex describes it | By hand in the app |
| E04-REQ-20, start fails | Start with an image while the agent's program is missing | The reason shows; text and image stay | Self-check |
| Recall | Send a text with an image, then press ↑ | The text comes back without the image | By hand in the app |
| Restored chat | Reopen a chat in which an image with text and an image alone were sent | Both messages show, each with a sign that it had an image | Self-check, and by hand |
| Keyboard and VoiceOver | Reach the paperclip and the × of an attachment with the keyboard, then with VoiceOver | Both work. VoiceOver reads "Attach files" and "Remove" with the name | By hand in the app |
| INV-1 | Attach an image with a made-up file name, write a made-up word and quit. Search `preferences.json` in `~/.config/session-composer/` for both | No match | By hand |
| INV-2 | Attach a file from an account's own folder | AgentPier passes on the path and does not open the file | Self-check |
| INV-3 | Compare the settings files of all accounts before and after sending images and files | Unchanged | By hand |
| INV-4 | Paste an image for the next message while the agent works, then force AgentPier to quit and reopen | The tab offers to continue, and the unsent image is back | By hand in the app |
| INV-6 | Attach a file in a tab of the second Codex account and ask for `$CODEX_HOME` and the folder | Both belong to the account and project the tab shows | By hand in the app |
| INV-7 | Restore a tab with an unsent image and wait one minute | No agent starts, and nothing is sent | By hand in the app |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent codex` | The installer finishes. The launcher has no paperclip and no file list, and pasting an image or typing `@` does what it did before | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added.

Verify: Paste a screenshot and mention a file with @, force-quit, reopen, send, and see the agent describe both; do it for Claude and for Codex.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-smart-input/epic-smart-input.md, section Requirements
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-3664 (message box with an attachment)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-3574 (file list)

## Notes

- Decision: 2026-12-26 — An image may have up to 20 MB, the largest size tried with both agents. Other files have no limit, because only their path is sent.
- Decision: 2026-12-26 — The paperclip is also in the message box of a new chat. The older frames draw it there, the newer frames 03a to 03c do not.
- Checked with real conversations, 2026-12-26: Claude (tried with Haiku) and Codex 0.180.0 both described a PNG, a HEIC image and a PNG of 20 MB, an image without text, and both read a file mentioned with `@`. Claude also read one with a space in its name, written as `@"shot one.png"`. JPEG, GIF, WebP and the quoted form in Codex were not tried.
- Checked: Codex gets an image as a local file. It still knew the image after the file was deleted, also after a restart. In the trial the file was deleted right after Codex had accepted the message.
- Checked: Codex does not refuse a missing image. It goes on and says that the image is missing, so AgentPier has to check before sending.
- Checked: Claude saves an image without its name, so a reopened Claude chat can only say that there was an image.
- For the builder: Claude takes images inside the message as base64. Its saved chat adds a line that begins with "[Image: source:", which must not show as Mansour's text.
- For the builder: a tab counts as empty today if it has no text. Esc, "unsent drafts" and saving must count attachments too.
