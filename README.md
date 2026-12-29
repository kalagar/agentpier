# AgentPier

**Claude Code and Codex in one Mac window.** Ask Claude to make a change, open a second tab for a Codex review, and run tests beside the chat. AgentPier groups chats by project and keeps each chat’s terminals together.

[Run the Mac app](#run-the-mac-app) · [Start a session](#start-a-session) · [Check account usage](#check-account-usage) · [Set up cmux](#set-up-cmux)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/dark.png">
  <img src="docs/screenshots/light.png" alt="AgentPier workspace with projects on the left, a Claude conversation in the middle and file changes on the right">
</picture>

*These are Figma previews. The Changes panel and some controls may differ from the app. Copilot is a design preview only.*

## Run the Mac app

You need macOS 15 or later, Git and Swift 6. For chat, install and sign in to [Claude Code](https://claude.com/claude-code) or [Codex](https://developers.openai.com/codex/cli/) on your Mac. You can use either one.

Run these commands in Terminal to try the app without replacing an installed copy.

```sh
git clone https://github.com/kalagar/agentpier.git
cd agentpier
./composer/scripts/build.sh --no-install
open composer/.build/bundle/AgentPier.app
```

The desktop app runs on its own. You only need the [cmux setup](#set-up-cmux) if you want to launch agents from cmux.

## Start a session

1. Press **⌘O** and choose a project folder.
2. Press **⌘N**. Pick an account, a model and an effort level. Effort controls how much work the model puts into its answer.
3. Enter a task and press **Return** to start (**⌘Return** adds a line). For example, try “Read the tests for the orders API. Which cases are missing?”

![New Claude chat with the task box, model and effort controls](docs/screenshots/new-chat.png)

Each chat gets its own tab. To get a second opinion, open another session in the same project and choose a different agent. Both agents can work on the same files. Ask one to review while the other makes edits.

Press **⌘K** to find a project, tab or past chat by name. AgentPier saves unsent drafts locally in `drafts.json`. Your agent may also keep its own chat history.

## Run tests beside the chat

Press **⌘T** to open a terminal beside the chat. Run your project's test command and compare the output with the agent's answer. Each chat keeps its own terminals. **⌘J** hides and shows the side panel. Drag its edge to change its width, or use the arrows button at its top right to cover the chat with it. The same button brings the chat back.

![Codex reviews test coverage beside three terminal tabs and a failed test](docs/screenshots/terminals.png)

## Check account usage

Send `/usage` in a chat to check the current account. AgentPier opens a usage window and keeps the command out of the conversation.

**Design preview.** The Settings screen below shows how you could compare limits and reset times across accounts. This view is not yet available on `main`.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/usage-dark.png">
  <img src="docs/screenshots/usage-light.png" alt="Accounts in Settings with separate five-hour and weekly limits for two Claude accounts">
</picture>

## Set up cmux

If you use [cmux](https://www.cmux.dev/), AgentPier can open each session in a new workspace. The installer adds account buttons to the toolbar and a Claude status line with the current model, Git branch, context use and plan limits.

**Before you install**, the script can install missing tools and change your cmux and Ghostty settings. It also installs `~/Applications/AgentPier.app`, adds `~/.claude/statusline.sh` and sets `statusLine` in each configured Claude account. Backups go in `~/.config/cmux-kit/backups/`.

From the cloned repository, run the guided setup.

```sh
./install.sh
```

Press Enter to accept the defaults or choose your own account labels. Quit and reopen cmux. Press **⌘N**, select a project and account, then press **Return** to launch.

### Keep work and personal accounts separate

The installer offers one or two Claude accounts and up to two Codex accounts. The default setup uses the first three rows below. You can change these names during setup, and each account's colour later in AgentPier under **Settings** (⌘,).

| Default label | Settings folder | Launch in cmux |
| --- | --- | --- |
| Claude Personal | `~/.claude` | ⌥⌘1 |
| Claude Work | `~/.claude-work` | ⌥⌘2 |
| Codex | `~/.codex` | ⌃⌥⌘X |
| Codex Work | `~/.codex-work` | ⌃⌥⌘Z |

Sign in to Claude Code when it opens. For Codex, run `codex login` for the first account or `CODEX_HOME=~/.codex-work codex login` for the second. The installer leaves your logins and Keychain items alone.

### Change or undo the setup

| Goal | Command |
| --- | --- |
| Preview the generated files in a temporary folder | `./install.sh --yes --home "$(mktemp -d)"` |
| Install with default answers | `./install.sh --yes` |
| Choose accounts again | `./install.sh --reconfigure` |
| Restore settings from the first backup | `./uninstall.sh` |

Account choices live in `~/.config/cmux-kit/accounts.json`. Save any later changes to your settings before restoring the first backup.

## Development

The [Swift package](composer/) contains the desktop app and launcher. The [account presets](config/presets.json) and [cmux generator](lib/generate-cmux-json.jq) control the installer defaults and toolbar.

From the repository root, build the app and run its self-check.

```sh
cd composer
swift build
swift run AgentPier --self-check
```

## License

AgentPier is an independent project under the [MIT license](LICENSE). Product names and logos belong to their owners.
