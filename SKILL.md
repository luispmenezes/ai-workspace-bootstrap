---
name: ai-workspace
description: Build or extend a multi-repo AI workspace — clone repos into repos/, scaffold the shared index, skills and memory, add or sync repos, refresh the cold-start index. Use when setting up a workspace over several git repos, or when asked to add a repo to one, sync the checkouts, or regenerate INDEX.md. Invoke directly with /ai-workspace [repo-urls | sync | index].
---

# Multi-repo AI workspace

You are in the root of a multi-repo AI workspace. Repos are plain, independent git
checkouts under `repos/`. This root is its own git repo and tracks everything except
`repos/`. There is no tooling to install and no submodules — `repos.txt` is the manifest,
you do the git work with bash.

Arguments: `$ARGUMENTS`

Pick the mode and do only that mode:

| condition | mode |
| --- | --- |
| no `repos.txt` here | **Bootstrap** (repos may already be in the arguments) |
| `repos.txt` exists and arguments look like repos (URL, `org/repo`, path) | **Add** |
| argument is `sync` | **Sync** |
| argument is `index` | **Index** |
| `repos.txt` exists, no arguments | ask which they want, then do it |

Two rules everywhere below: **every git command for N repos runs in one bash call with
`&` and `wait`** — never sequentially, never one tool call per repo. And **never touch a
user's working tree**: no pull, no checkout, no stash, no reset.

## Bootstrap

1. If the arguments already name repos, use them and skip ahead. Otherwise ask for them
   in one message: full git URLs, `org/repo` GitHub shorthand, or local paths, a pasted
   list is fine. Either way invite two optional lines — what the product is, and which
   repo is the front door. That is context you cannot read off the code and it is what
   makes the index worth loading.
2. Write `repos.txt` — one line per repo, `<git-url><TAB><local-dir>`, `#` comments
   allowed. Expand `org/repo` to `git@github.com:org/repo.git`. `local-dir` is the URL
   basename without `.git`; if two repos collide, prefix with the org.
3. Clone them all in parallel, one bash call:
   `while read -r u d _; do (git clone -q "$u" "repos/$d" && echo "ok $d" || echo "FAIL $d") & done < repos.txt; wait`
   Report failures plainly (usually SSH access or a private repo) and continue with the
   rest — a partial workspace is fine and re-runnable with `/ai-workspace sync`.
4. Write the scaffold (below).
5. Do **Index**.
6. `git init` here, `git add -A`, commit `bootstrap workspace`. If git has no
   `user.name`/`user.email`, say so and skip the commit rather than guessing one.
7. Report the tree, anything that failed, and: `/ai-workspace <url>` to add a repo, `/ai-workspace sync`,
   `/ai-workspace index`.

## Add

Clone the given repos in parallel as above, append them to `repos.txt`, skip any URL
already listed. Then update **only** the affected entries and edges in `INDEX.md` — do
not rewrite the whole file.

## Sync

Read `repos.txt`. In one bash call, in parallel: clone whatever is missing and
`git fetch --all --prune` whatever is present. Then one table: repo, current branch,
ahead/behind upstream, dirty file count. Flag repos in `repos/` that are not in the
manifest, and manifest lines whose clone failed.

## Index

Rewrite `INDEX.md`. This is the workspace's cold-start document: a session that has read
only this file should know what the product is, how the pieces fit, and which repo to
open.

Read the repos with one subagent each, every subagent returning notes for its own repo
only. **Put all N of those calls in one message** — one turn containing N tool calls, so
they run at once. One subagent per turn is the usual way this ends up slow, and with ten
repos it is the difference between a minute and ten. If you have already sent one alone,
send all the remaining ones together.

Establish cross-repo edges from evidence, never from names — imports of a sibling's
published package, HTTP/gRPC clients pointing at a sibling service, `docker-compose`
services, shared protos/OpenAPI/SQL schemas, CI that checks out another repo, a lockfile
entry resolving to a sibling's git URL. Anything you cannot verify, leave out.

Write **About** and **Architecture** from the READMEs, the deploy/compose/CI files, and
whatever the user told you at bootstrap. If `About` still comes out vague, ask the user
one question rather than inventing a mission statement — a wrong architecture summary is
worse than no summary, every future session inherits it.

`INDEX.md` is imported by `CLAUDE.md`, so it loads into every session in this workspace.
Keep it skimmable: no boilerplate, no headings deeper than `###`, per-repo entries 4-7
lines. Shape:

````md
# <workspace> — index

## About
<2-4 lines: what the product does, who uses it, what state it is in>

## Architecture
<5-10 lines: how one request or job flows through these repos, where state lives, where
the shared contracts live. A small ascii sketch if it earns its space.>

### Cross-repo edges
- `web` → `api` — REST, `/orders`
- `web`, `api` → `schema` — `@acme/schema` types

## Repos
### `repos/api`
- **owns** <the thing to open this repo for>
- **stack** <language, framework, notable infra>
- **entry** <file or command that starts it>
- **test** <the exact command>
- **talks to** <siblings, and how>
````

## Scaffold

```
CLAUDE.md            conventions — imports INDEX.md and memory/MEMORY.md
AGENTS.md            symlink -> CLAUDE.md   (Codex, Jules, and other agents)
GEMINI.md            symlink -> CLAUDE.md
INDEX.md             cold start: about, architecture, repos
repos.txt            manifest
memory/MEMORY.md     durable cross-repo knowledge, index + format
skills/              symlink -> .claude/skills   (so non-Claude agents find them)
.claude/skills/      shared skills — already holds `ai-workspace/`, this skill
docs/                architecture, decisions, runbooks
repos/               the checkouts, gitignored
```

`mkdir -p memory docs .claude/skills repos` and `.gitkeep` the empty ones. Symlinks with
relative targets so the workspace stays portable:
`ln -s CLAUDE.md AGENTS.md; ln -s CLAUDE.md GEMINI.md; ln -s .claude/skills skills`.
`CLAUDE.md` is the real file because its `@import` syntax is Claude-specific; `skills/`
and `memory/` hold plain markdown any agent can read, so they live at the root.

`.gitignore`:

````
repos/
.DS_Store
````

`memory/MEMORY.md`:

````md
# Memory

Durable knowledge about this workspace that no repo's code or git history records.
One fact per file in `memory/`, one line per fact here. Plain markdown — any agent
can read it.

File format:

```md
---
name: <kebab-case-slug>
description: <one line, used to decide relevance>
type: decision | gotcha | project | reference
repos: [api, web]   # which repos this touches, omit if workspace-wide
---

<the fact. For a decision, add **Why:** and what was rejected. Link others with [[slug]].>
```

Write one when you learn something that would cost the next session real time: a
cross-repo ordering constraint, why an approach was rejected, a deploy gotcha, a
non-obvious owner. Do not write down what the code, the README, or `git log` already
says. Fix or delete entries that turn out to be wrong.

## Index

<!-- - [Title](slug.md) — hook -->
````

`CLAUDE.md` — exactly this, with the repo table filled in from `repos.txt` (one short
line each; the `/ai-workspace index` pass will sharpen them):

````md
# <workspace name> — AI workspace

Multi-repo workspace. The repos under `repos/` are independent git checkouts. This root
is its own git repo and tracks everything except `repos/`.

<the one-line "what the product is" the user gave, if they gave one>

| repo | what it is |
| --- | --- |
| `repos/<dir>` | <one line> |

- `INDEX.md` — what each repo owns and how they connect. `/ai-workspace index` refreshes it.
- `repos.txt` — the manifest. `/ai-workspace <url>` adds a repo, `/ai-workspace sync` clones what's missing.
- `memory/` — durable cross-repo knowledge; write there when you learn something lasting.
- `docs/` — cross-repo docs: architecture, decisions, runbooks.
- `skills/` — skills shared by every repo here (real path `.claude/skills/`).

## Working across repos

- Read `INDEX.md` before searching — it says which repo owns what.
- One feature = the same branch name in every repo it touches, one commit and one PR per
  repo, PRs cross-linked in their descriptions. Land the dependency before the caller.
- This root and each repo are separate git repos: never stage or commit across them in
  one step, and never `git add` from the root expecting to pick up repo changes.
- Fan out with `for d in repos/*/; do git -C "$d" ...; done`, in one call, `&` + `wait`.
- A repo's own `CLAUDE.md` applies while you work inside it and wins on that repo's
  conventions.
- Refresh `INDEX.md` after adding or removing a repo, or reshaping one substantially.

@INDEX.md
@memory/MEMORY.md
````
