#!/bin/sh
# Inflate the full workspace around this repo.
#
#   mkdir myworkspace && cd myworkspace
#   git clone <your-ai-workspace-repo>
#   ./ai-workspace/inflate.sh
#
# Rebuilds the symlink layer in the parent directory and clones every repo in
# repos.txt into ../repos/. Idempotent — re-run it to repair symlinks or to pick
# up repos added to the manifest since.
set -eu

repo_dir=$(cd "$(dirname "$0")" && pwd)
repo_name=$(basename "$repo_dir")
root=$(dirname "$repo_dir")

echo "workspace root: $root"
echo "this repo:      $repo_name/"
echo

# The root mirrors this repo's layout with relative symlinks, so CLAUDE.md's
# @INDEX.md and @memory/MEMORY.md imports resolve the same whether an agent starts
# at the root or inside this repo.
for f in CLAUDE.md AGENTS.md GEMINI.md INDEX.md repos.txt memory plans docs .claude; do
	[ -e "$repo_dir/$f" ] || continue
	ln -sfn "$repo_name/$f" "$root/$f"
done
ln -sfn "$repo_name/.claude/skills" "$root/skills"
echo "symlinks: ok"

mkdir -p "$root/repos"
while read -r url dir _ || [ -n "${url:-}" ]; do
	case "$url" in \#* | '') continue ;; esac
	[ -n "${dir:-}" ] || dir=$(basename "$url" .git)
	if [ -d "$root/repos/$dir/.git" ]; then
		echo "have $dir"
	else
		(git clone -q "$url" "$root/repos/$dir" && echo "ok   $dir" || echo "FAIL $dir") &
	fi
done <"$repo_dir/repos.txt"
wait

echo
missing=''
for d in $(awk '!/^#/ && NF {print ($2 != "" ? $2 : $1)}' "$repo_dir/repos.txt"); do
	d=$(basename "$d" .git)
	if [ -d "$root/repos/$d/.git" ]; then
		printf '  %-16s %-10s %s\n' "$d" \
			"$(git -C "$root/repos/$d" branch --show-current)" \
			"$(git -C "$root/repos/$d" log -1 --format='%h %s' 2>/dev/null | cut -c1-52)"
	else
		missing="$missing $d"
	fi
done

if [ -n "$missing" ]; then
	echo
	echo "Missing:$missing"
	echo "For a private org, GitHub answers 404 — not 403 — to an account without"
	echo "access, so a permissions problem looks identical to a wrong URL. Check that"
	echo "your active GitHub identity can see the org, then re-run."
	exit 1
fi

echo
echo "Done. Open $root and start from CLAUDE.md."
