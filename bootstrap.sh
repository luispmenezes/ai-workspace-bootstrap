#!/bin/sh
# ai-workspace-bootstrap — make the folder, hand the rest to Claude.
#
#   curl -fsSL https://raw.githubusercontent.com/luispmenezes/ai-workspace-bootstrap/main/bootstrap.sh | sh
#
# WS_DIR=<path> skips the prompt and does not launch Claude (for scripts/tests).
# WS_MD=<url|file://path> overrides where SKILL.md comes from.
set -eu

MD=${WS_MD:-https://raw.githubusercontent.com/luispmenezes/ai-workspace-bootstrap/main/SKILL.md}

if [ -n "${WS_DIR:-}" ]; then
	dir=$WS_DIR
else
	printf 'Workspace directory [./ai-workspace]: ' >&2
	IFS= read -r dir </dev/tty || dir=''
	[ -n "$dir" ] || dir=./ai-workspace
fi

mkdir -p "$dir/.claude/skills/ai-workspace"
cd "$dir"
curl -fsSL "$MD" -o .claude/skills/ai-workspace/SKILL.md

echo "Workspace root: $(pwd)" >&2
next="cd $(pwd) && claude \"/ai-workspace\""

if [ -n "${WS_DIR:-}" ]; then
	echo "Next: $next" >&2
elif ! command -v claude >/dev/null; then
	echo "claude not on PATH. Install it, then: $next" >&2
elif [ -n "${CLAUDECODE:-}" ]; then
	# Nesting a TUI inside a Claude Code shell renders but never gets the keyboard.
	echo "Already inside Claude Code — open a terminal in the new folder and run:" >&2
	echo "  $next" >&2
elif [ -t 1 ] && { : </dev/tty; } 2>/dev/null; then
	# Deliberately not exec. A session that dies without restoring the terminal leaves
	# it in raw mode — no echo, and -isig means Ctrl-C is dead too. Staying alive as
	# the parent means there is always something left to put it back.
	trap 'stty sane </dev/tty 2>/dev/null || true' EXIT HUP INT TERM
	claude "/ai-workspace" </dev/tty >/dev/tty 2>/dev/tty || true
else
	echo "No interactive terminal here — run: $next" >&2
fi
