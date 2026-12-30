<!-- Verified 2026-12-26 against 6f7422e. -->

# AgentPier

macOS 15+ launcher and workspace for Claude Code and Codex. A Swift 6 package in
`composer/` (SwiftUI, AppKit, SwiftTerm) plus zsh and jq installers for cmux.

## Policy

- Do not run `./install.sh`, `./uninstall.sh`, `./update.sh` or
  `composer/scripts/build.sh` without flags unless asked: they replace the user's installed app and config.
  Use the sandbox and `--no-install` forms below.
- Never store prompt text in preferences.
- The launcher must not write to agent settings. Only `install.sh` sets
  `statusLine`.
- Never touch logins, tokens, Keychain items or `.claude.json`.

## Where things are

- Entry point and mode selection: `composer/Sources/AgentPier/App/main.swift`,
  `composer/Support/agentpier`.
- Changing colours or other UI tokens: `composer/Sources/AgentPier/DesignSystem/Theme.swift`.
- Changing how the Changes tab draws diffs (`@pierre/diffs`): `composer/diff-viewer/viewer.js`,
  then `npm ci --ignore-scripts && npm run build` there. The output in `composer/Support/DiffViewer` is committed.
- Changing account defaults: `config/presets.json`.
- Changing the cmux toolbar or actions: `lib/generate-cmux-json.jq`,
  `cmux/cmux.base.json`.

## Running and verifying

- Compile check: `cd composer && swift build`.
- Self-check of parsers, tabs, search and approvals (about 30 s):
  `cd composer && swift run AgentPier --self-check`.
- Run the code beside the installed app, with its own home folder:
  `./composer/scripts/scratch-app.sh`.
- App bundle without installing: `./composer/scripts/build.sh --no-install`.
- Update script check: `./update.sh --no-pull --no-install`.
- Installer check: `./install.sh --yes --home "$(mktemp -d)"`.
- There is no test target or CI; say what you checked by hand.

## Conventions that differ from defaults

- The package uses Swift language mode v5, not v6.
- In views, take colours from `Theme`; do not add raw hex values.
- Product versions: 1 is the Mac app (`_bmad-output/initiative-desktop-app/` and
  `_bmad-output/backlog/`), 2 the terminal app (`_bmad-output/initiative-terminal-app/`),
  3 an Electron app, not planned yet. Keep the Mac app working until version 3.
