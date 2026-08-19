#!/bin/sh
# Self-check. Covers what a headless test can reach: the container/repo layout that
# bootstrap.sh creates, and inflate.sh's symlink layer, parallel clone, idempotence and
# missing-repo exit. The skill's own behaviour needs a real session.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
fail() { echo "FAIL: $1"; exit 1; }

# --- bootstrap.sh: container dir + nested repo + skill + .claude symlink
WS_DIR="$t/ws" WS_MD="file://$here/SKILL.md" sh "$here/bootstrap.sh" >/dev/null 2>&1
skill=$t/ws/ai-workspace/.claude/skills/ai-workspace/SKILL.md
grep -q '^name: ai-workspace' "$skill" || fail "skill not installed"
[ -d "$t/ws/ai-workspace/.git" ] || fail "ai-workspace is not a git repo"
[ -L "$t/ws/.claude" ] || fail ".claude is not a symlink"
[ -f "$t/ws/.claude/skills/ai-workspace/SKILL.md" ] || fail "skill unreachable through symlink"
if [ -d "$t/ws/.git" ]; then fail "container root must not be a git repo"; fi

# --- fixtures: two clonable local repos, one bogus entry
for r in api web; do
	mkdir -p "$t/src/$r"
	git init -q "$t/src/$r"
	echo "# $r" >"$t/src/$r/README.md"
	git -C "$t/src/$r" add -A
	git -C "$t/src/$r" -c user.email=t@t -c user.name=t commit -qm init
done

meta=$t/ws/ai-workspace
mkdir -p "$meta/memory" "$meta/plans/archive" "$meta/docs"
: >"$meta/CLAUDE.md"
: >"$meta/INDEX.md"
printf '# c\n%s\tapi\n%s\tweb\n' "$t/src/api" "$t/src/web" >"$meta/repos.txt"
cp "$here/inflate.sh" "$meta/inflate.sh"
chmod +x "$meta/inflate.sh"

# --- inflate: symlink layer + clones
"$meta/inflate.sh" >/dev/null || fail "inflate exited non-zero"
for f in CLAUDE.md INDEX.md repos.txt memory plans docs .claude; do
	[ -L "$t/ws/$f" ] || fail "$f is not a symlink"
	[ -e "$t/ws/$f" ] || fail "$f symlink is broken"
	case "$(readlink "$t/ws/$f")" in ai-workspace/*) ;; *) fail "$f symlink is not relative" ;; esac
done
[ -e "$t/ws/skills/ai-workspace/SKILL.md" ] || fail "skills symlink broken"
[ -f "$t/ws/repos/api/README.md" ] || fail "api not cloned"
[ -f "$t/ws/repos/web/README.md" ] || fail "web not cloned"
if [ -d "$t/ws/repos/.git" ]; then fail "repos/ must not be a repo"; fi

# CLAUDE.md's @INDEX.md and @memory/MEMORY.md must resolve from either start point,
# which is the whole reason the root mirrors the layout file by file
: >"$meta/memory/MEMORY.md"
for start in "$t/ws" "$meta"; do
	[ -e "$start/INDEX.md" ] || fail "@INDEX.md unresolvable from $start"
	[ -e "$start/memory/MEMORY.md" ] || fail "@memory/MEMORY.md unresolvable from $start"
done

# --- idempotent: second run clones nothing, keeps links
"$meta/inflate.sh" >"$t/second.log" || fail "second inflate exited non-zero"
grep -q 'have api' "$t/second.log" || fail "second run re-cloned api"
[ -e "$t/ws/CLAUDE.md" ] || fail "second run broke symlinks"

# --- a manifest entry with no checkout must fail loudly with the access hint
printf '%s\tghost\n' "$t/src/nonexistent" >>"$meta/repos.txt"
if "$meta/inflate.sh" >"$t/third.log" 2>&1; then fail "missing repo did not exit non-zero"; fi
grep -q 'Missing:' "$t/third.log" || fail "no missing-repo report"
grep -q '404' "$t/third.log" || fail "no 404-not-403 hint"

echo ok
