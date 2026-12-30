# Two Claude accounts in AgentPier

## The idea

One `claude` binary, one config folder per account. `CLAUDE_CONFIG_DIR` picks the
folder, and each folder has its own login and settings.

| Account         | Folder           | Command                                           |
|-----------------|------------------|---------------------------------------------------|
| Claude Personal | `~/.claude`      | `env -u CLAUDE_CONFIG_DIR claude`                 |
| Claude Work     | `~/.claude-work` | `env CLAUDE_CONFIG_DIR="$HOME/.claude-work" claude` |

No token copying, no logout and login to switch. Both can run at the same time.

**The trap:** for the default account, *unset* the variable. Setting it to
`~/.claude` explicitly makes Claude Code use a different Keychain login.

## Try it by hand

```bash
CLAUDE_CONFIG_DIR="$HOME/.claude-work" claude auth login
```

```bash
CLAUDE_CONFIG_DIR="$HOME/.claude-work" claude auth status
```

## How the project does it

1. **Account list is data.** Defaults are in `config/presets.json`. `install.sh`
   asks for 1 or 2 Claude accounts and writes `~/.config/cmux-kit/accounts.json`
   (`id`, `provider`, `label`, `home`, colours).
2. **The app reads that list once per launch.** `AccountRegistry` in
   `composer/Sources/AgentPier/Agents/Agent.swift`. If the file is missing, it
   uses built-in defaults.
3. **One place builds the command.** `AgentID.executablePrefix` (same file) is
   used for terminal launches, chats, side chats and sign-in.
   `AgentID.processEnvironment` does the same for helper processes.
4. **Status and sign-out** (`Workspace/AuthStatus.swift`): remove any inherited
   `CLAUDE_CONFIG_DIR`, add this account's, then run `claude auth status` or
   `claude auth logout`.
5. **Sign-in** (`SessionLauncher.stageLogin`): create the folder, then run
   `claude auth login` with the same prefix.
6. **cmux buttons:** `lib/generate-cmux-json.jq` builds the same commands.
7. **Status line:** `install.sh` sets `statusLine` in each folder's
   `settings.json`. `claude/statusline.sh` finds the account from the
   transcript path and shows its badge.

## Rules

- Never read, copy or write tokens, Keychain items or `.claude.json`. The CLI
  owns the login.
- The launcher never writes agent settings. Only `install.sh` sets `statusLine`.
- Do not hardcode two accounts in the UI. Loop over the account list.
- Each folder is separate: settings, history, MCP servers, skills and the user
  `CLAUDE.md` in one are not shared with the other.

## Codex, briefly

Same pattern with `CODEX_HOME`: `~/.codex` and `~/.codex-work`. The default
account runs plain `codex`. Sign in with `codex login`.
