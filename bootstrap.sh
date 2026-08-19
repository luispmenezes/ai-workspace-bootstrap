#!/bin/sh
# ai-workspace-bootstrap — make the folder, install the skill, print the command.
#
#   curl -fsSL https://raw.githubusercontent.com/luispmenezes/ai-workspace-bootstrap/main/bootstrap.sh | sh
#
# It deliberately does not launch Claude for you. Handing a TUI the terminal from
# inside a `curl | sh` pipeline is unreliable, and when it fails it takes the
# keyboard with it. One extra paste is worth not having to kill a session.
#
# WS_DIR=<path> skips the prompt. WS_MD=<url|file://path> overrides the skill source.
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

echo >&2
echo "Workspace root: $(pwd)" >&2
echo "Skill installed: .claude/skills/ai-workspace/SKILL.md" >&2
echo >&2
echo "Now run:" >&2
echo "  cd $(pwd) && claude \"/ai-workspace\"" >&2
command -v claude >/dev/null || echo >&2 "  (claude is not on PATH — install it first)"
echo >&2
