# AgentPier

Native macOS (SwiftUI + AppKit) launcher for Claude and Codex sessions. One
app, three ways in, all sharing the same accounts, projects, preferences and
model lists:

| How | What you get |
| --- | --- |
| `agentpier` (any terminal: cmux, ZenTerm, Terminal, iTerm…) | **Terminal composer.** Text menus to pick account, project, model, effort and a first prompt. Press ↩ and the agent starts right in this terminal. `w` opens it in a new cmux workspace / ZenTerm tab instead. |
| `agentpier --gui [agent]` (or the cmux toolbar buttons) | **Native composer window**, then the session opens in a new cmux workspace or ZenTerm tab. |
| Open AgentPier.app (Dock/Finder, or `agentpier --app`) | **Desktop app** with the full workspace and chat. Uses SwiftTerm for terminals. |

## Terminal composer

```sh
agentpier                      # pick everything interactively
agentpier claude-work          # account preselected (id, or claude / codex)
agentpier -a codex -p ~/code/api -m gpt-5 -e high --prompt "fix the tests" --yes
```

The summary screen shows the current choice. Keys: `a` account · `p` project ·
`m` model · `e` effort · `t` prompt · `↩` start here · `w` new tab/workspace
(inside cmux or ZenTerm) · `q` quit. The project defaults to the current
folder. `--tab` always opens a new tab/workspace, `--yes` skips the screen when
account and project are known.

## Desktop app

The sidebar lists projects; each has its own row of chats. Each chat has its own
tabs in the side panel on the right, for now terminals. All of them run in the
folder of the project, and keep running while another chat or project is in
front.

| Keys | Action |
| --- | --- |
| ⌘O | Add a project |
| ⌘N / ⌘T | New chat / new terminal beside the chat |
| ⌘K | Search open tabs, past conversations, projects and actions by name |
| ⇧⌘M / ⇧⌘E | Model / effort menu of a new chat |
| ⌘W | Close the side panel tab that has the keyboard, otherwise the chat (in other windows: close the window) |
| ⇧⌘T | Reopen the last closed chat with its terminals, until the app quits |
| ⇧⌘W | Close the window; quits the app, or once the last working agent finishes |
| ⌘J | Show or hide the side panel |

A session tab shows Working, Needs you, Finished (until you open it), Idle or
Stopped. A new one starts with the account, model and effort last used in the
project. Removing a project closes its tabs; the folder and conversations stay.

"Earlier" under the selected project, and "Continue in" on a new chat, show its
three latest past conversations from all accounts, also those started in a
terminal or in the official apps. A click opens one as a tab. In the sidebar, →
goes from the project to its conversations, ↑ and ↓ move, and ↩ opens.
AgentPier reads them from the agents' own files and keeps no copy. "Show all"
searches all past conversations of the project.

In the search, ↑ and ↓ move and ↩ opens. A past conversation takes an unused tab
in front; ⌘↩ always opens a new one. Message texts are not searched.

After a restart or a crash, all projects, tabs and unsent text come back. A
terminal gets a fresh shell. If the account of a tab is no longer
configured, the tab says so and does not run under another one.

The desktop app keeps these files in `~/.config/session-composer/`:

| File | Content |
| --- | --- |
| `sessions.json` | Projects and tabs, without any message text |
| `drafts.json` | Unsent text; removed from it once sent |
| `restores.txt` | How many tabs came back at each start, and how many failed |
| `days.txt` | The days on which you sent a message, one `yyyy-MM-dd` per line |

A file that cannot be read is renamed to `….damaged-<time>.json`, never
overwritten. Unsent text is then set aside with the damaged tabs.

## How the window composer fits together

```
cmux toolbar icon ─► cmux action "compose-<agent>"
   └─► ~/.local/bin/agentpier --gui <agent>   temporary helper tab/pane
         └─► AgentPier.app --agent <agent>    (native window)
               ├─ in cmux:    cmux new-workspace --name … --cwd <project> --command "zsh <one-shot script>"
               └─ in ZenTerm: zen pane run --cwd <project> --tab --focus --outlive-parent --name … -- zsh <one-shot script>
         helper tab closes itself
```

cmux's socket only accepts processes started inside cmux, which is why the
window composer runs from a helper tab there. `zen` works from any process.
The terminal is detected from `CMUX_SURFACE_ID` / `HC_TERMINAL_ID`.

The one-shot script lives in `~/.cache/agentpier/run` (mode 0700). It
reads the prompt file and deletes it, deletes itself, `cd`s into the project
(it stops with an error if the folder is missing and never falls back to
another directory), and then execs the same command the original toolbar
action used. The agents launched are:

| Account label | Command (unchanged from your original cmux actions) |
| --- | --- |
| Claude Personal | `env -u CLAUDE_CONFIG_DIR claude [--model M] [--effort E] [-- prompt]` |
| Claude Work | `env CLAUDE_CONFIG_DIR="$HOME/.claude-work" claude …` |
| Codex | `codex [--model M] [-c model_reasoning_effort="E"] [prompt]` |

Choosing **Default** for the model or effort passes no flag, so the agent's
own configuration applies. The launcher never writes to agent settings.

### Models and effort
- **Claude**: models come live from the installed Claude Code (its `initialize`
  reply), including versions, efforts and older versions. No prompt is sent.
  Until the first reply, only the family names are shown.
- **Codex**: models come live from `codex app-server` (`model/list`), including
  each model's supported efforts and their descriptions. Nothing is hardcoded.
- The list is refreshed for each new tab and cached per account in
  `~/Library/Caches/AgentPier/`. If live
  discovery fails, the cached list is shown with a stale-data warning.

### Preferences
`~/.config/session-composer/preferences.json` holds:
- recent projects (up to 10)
- favorites
- last agent, overall and per project
- the model picked last per agent, for all new chats in every project
- the last effort per agent, and per project+agent
- the zoom of the whole app, in percent
- the colour chosen per account in Settings

It never holds prompt text. Unsent text of the desktop app is in `drafts.json`.

## Build / update

```sh
~/agentpier/composer/scripts/build.sh            # build, sign ad hoc, install
~/agentpier/composer/scripts/build.sh --no-install
```

This installs `~/Applications/AgentPier.app` and
`~/.local/bin/agentpier`.

## Keyboard (window composer)

| Keys | Action |
| --- | --- |
| ⌘N (in cmux, via the toolbar action) | Open the window composer with the last-used agent |
| ↩ | Start session or send the message |
| ⌘↩ | New line in a message |
| Esc | Close dropdown, then cancel (no workspace is created) |
| ⌘O | Browse for folder |
| ⌘F | Search projects |
| ⌘1 / ⌘2 / ⌘3 | Claude Personal / Claude Work / Codex |
| ⇧⌘M · ⇧⌘E · ⇧⌘A | Model · effort · agent dropdowns |
| ⌘+ · ⌘− · ⌘0 | Zoom in · out · back to 100%, also in the desktop app |
| ↑ ↓ ↩ 1–9 | Navigate and choose in dropdowns |
| Tab | Move focus out of the prompt |

You can also drop a folder onto the window to select it.

## Accounts

Accounts come from `~/.config/cmux-kit/accounts.json`, which AgentPier's installer
writes. Without that file the composer falls back to Claude Personal, Claude
Work and Codex. ⌘1…⌘N follow the order of the file.

## Uninstall

Run `../uninstall.sh` from the composer folder.
