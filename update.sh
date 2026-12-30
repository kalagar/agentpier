#!/bin/zsh
# Install AgentPier, or update it: pulls the latest code, builds the app and
# replaces the installed one. For the cmux setup, see install.sh.
#
#   ./update.sh               pull, build and install
#   ./update.sh --no-pull     install the code as it is here
#   ./update.sh --no-install  build only; the installed app stays
set -euo pipefail

# In braces, so zsh reads all of it before a pull can change this file.
{
  root=${0:A:h}
  pull=1
  build_args=()
  for arg in "$@"; do
    case $arg in
      --no-pull) pull=0 ;;
      --no-install) build_args=(--no-install) ;;
      -h|--help) sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
      *) print -u2 "Unknown option: $arg (see --help)"; exit 2 ;;
    esac
  done
  die() { print -u2 -r -- "$1"; exit 1; }

  [[ $(uname -s) == Darwin ]] || die "AgentPier needs macOS."
  macos=$(sw_vers -productVersion)
  (( ${macos%%.*} >= 15 )) || die "macOS 15 or later is required (found $macos)."
  xcode-select -p >/dev/null 2>&1 || die "Apple Command Line Tools are needed. Run: xcode-select --install"

  if (( pull )); then
    if git -C "$root" rev-parse --abbrev-ref '@{upstream}' >/dev/null 2>&1; then
      print "Pulling the latest code…"
      git -C "$root" pull --ff-only ||
        die "Could not pull. Fix that first, or run ./update.sh --no-pull to install the code as it is."
    else
      print "No upstream branch to pull from; using the code as it is."
    fi
  fi

  print "Building AgentPier…"
  "$root/composer/scripts/build.sh" "${build_args[@]}"

  if (( ${#build_args} )); then
    print "Built $root/composer/.build/bundle/AgentPier.app (not installed)."
  elif pgrep -f "$HOME/Applications/AgentPier.app/Contents/MacOS/AgentPier" >/dev/null; then
    # Not quit here: that would end the running chats.
    print "AgentPier is running. Quit and reopen it to use the new version."
  else
    print "Done. Open it with: open ~/Applications/AgentPier.app"
  fi
  exit
}
