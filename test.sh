#!/bin/sh
# Self-check: the script makes the folder and installs the ai-workspace skill in it.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT

WS_DIR="$t/ws" WS_MD="file://$here/SKILL.md" sh "$here/bootstrap.sh" >/dev/null 2>&1
grep -q 'Multi-repo AI workspace' "$t/ws/.claude/skills/ai-workspace/SKILL.md" || { echo "FAIL: skill not installed"; exit 1; }
grep -q '^name: ai-workspace' "$t/ws/.claude/skills/ai-workspace/SKILL.md" || { echo "FAIL: no frontmatter"; exit 1; }
echo ok
