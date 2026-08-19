#!/bin/sh
# ai-workspace-bootstrap — make the container dir, install the skill, print the command.
#
#   curl -fsSL https://raw.githubusercontent.com/luispmenezes/ai-workspace-bootstrap/main/bootstrap.sh | sh
#
# Creates <dir>/ai-workspace/ as a git repo holding the skill, and symlinks the
# container's .claude into it. Claude does the rest: clones your repos, writes the
# brief, the index, memory and plans.
#
# It deliberately does not launch Claude for you. Handing a TUI the terminal from
# inside a `curl | sh` pipeline is unreliable, and when it fails it takes the
# keyboard with it. One extra paste is worth not having to kill a session.
#
# WS_DIR=<path> skips the prompt. WS_MD=<url|file://path> overrides the skill source.
set -eu

BASE=https://raw.githubusercontent.com/luispmenezes/ai-workspace-bootstrap/main
MD=${WS_MD:-$BASE/SKILL.md}

if [ -n "${WS_DIR:-}" ]; then
	dir=$WS_DIR
else
	printf 'Workspace directory [./ai-workspace]: ' >&2
	IFS= read -r dir </dev/tty || dir=''
	[ -n "$dir" ] || dir=./ai-workspace
fi

mkdir -p "$dir/ai-workspace/.claude/skills/ai-workspace"
cd "$dir"
curl -fsSL "$MD" -o ai-workspace/.claude/skills/ai-workspace/SKILL.md
[ -d ai-workspace/.git ] || git init -q ai-workspace
ln -sfn ai-workspace/.claude .claude

echo >&2
echo "Container:  $(pwd)" >&2
echo "Repo:       ai-workspace/  (git, holds the brief, index, memory, plans, skills)" >&2
echo "Skill:      ai-workspace/.claude/skills/ai-workspace/SKILL.md" >&2
echo >&2
echo "Now run:" >&2
echo "  cd $(pwd) && claude \"/ai-workspace\"" >&2
command -v claude >/dev/null || echo >&2 "  (claude is not on PATH — install it first)"
echo >&2
