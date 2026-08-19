---
name: ai-workspace
description: Build or extend a multi-repo AI workspace — a container folder holding several git checkouts plus one nested git repo that carries the shared brief, index, plans, memory and skills. Use when setting up a workspace over several repos, or when asked to add a repo, sync the checkouts, refresh INDEX.md, or publish the workspace repo. Invoke directly with /ai-workspace [repo-urls | sync | index].
---

# Multi-repo AI workspace

The layout you are building or maintaining:

```
myworkspace/                 container dir, deliberately NOT a git repo
├── ai-workspace/            a real git repo — the whole brain, publishable on its own
│   ├── CLAUDE.md            the brief + working agreement; imports INDEX.md and memory
│   ├── AGENTS.md            symlink -> CLAUDE.md   (Codex, Jules, …)
│   ├── GEMINI.md            symlink -> CLAUDE.md
│   ├── INDEX.md             cold start: about, architecture, what each repo owns
│   ├── repos.txt            manifest, <git-url><TAB><local-dir> per line
│   ├── memory/              durable facts, one per file, + MEMORY.md index
│   ├── plans/               one file per feature, archive/ for landed work
│   ├── docs/                architecture, contracts, data model, deployment
│   ├── inflate.sh           rebuilds the symlinks and clones the manifest
│   └── .claude/skills/      skills shared by every repo, incl. this one
├── CLAUDE.md -> ai-workspace/CLAUDE.md      … and the same for AGENTS.md, GEMINI.md,
├── .claude   -> ai-workspace/.claude            INDEX.md, repos.txt, memory, plans, docs
├── skills    -> ai-workspace/.claude/skills
└── repos/                   the checkouts — outside the repo, so nothing can stage them
    ├── api/
    └── web/
```

Three things about that shape are load-bearing, so do not "simplify" them:

- **The repo is nested inside the container, not a sibling.** Relative symlinks
  (`ai-workspace/CLAUDE.md`) survive renaming or moving the container; `../ai-workspace/…`
  would not. One clone brings the whole brain.
- **The root mirrors the repo's layout** file by file instead of being one directory
  symlink, because `CLAUDE.md`'s `@INDEX.md` and `@memory/MEMORY.md` imports resolve
  relative to the file — mirroring makes them resolve identically whether an agent starts
  at the container root or inside the repo.
- **The root is not a git repo.** Everything durable is in `ai-workspace/`, and `repos/`
  holds independent checkouts. A repo at the root would either swallow them or need to
  ignore them, and it invites `git add -A` from the root — the exact cross-repo staging
  mistake the working agreement warns against.

Arguments: `$ARGUMENTS`

| condition | mode |
| --- | --- |
| no `ai-workspace/repos.txt` yet | **Bootstrap** (repos may already be in the arguments) |
| manifest exists and arguments look like repos | **Add** |
| argument is `sync` | **Sync** |
| argument is `index` | **Index** |
| argument is `publish` | **Publish** |
| manifest exists, no arguments | ask which they want, then do it |

## Two hard rules

**Fan out in one message.** Any time you have N independent repos to clone, read, or query,
your next message contains N tool calls and nothing else. Not one call, then another next
turn — that is the single most common way this skill runs ten times slower than it should,
and it has happened enough that you should treat a lone repo-scoped call as a bug. If you
have already sent one on its own, send every remaining one together now.

**Never touch a working tree.** No pull, no checkout, no stash, no reset, no commit inside
`repos/*`. You clone, you fetch, you read. The user's uncommitted work is theirs.

## Bootstrap

1. If the arguments already name repos, use them. Otherwise ask, in one message: full git
   URLs, `org/repo` shorthand, or local paths — a pasted list is fine. In the same message
   ask for two optional lines: what the product is, and which repo is the front door. You
   cannot read intent off code, and `CLAUDE.md` is much worse without it.
2. Create `ai-workspace/` in the container dir and `git init` it. Write
   `ai-workspace/repos.txt` — `<git-url><TAB><local-dir>`, `#` comments allowed. Expand
   `org/repo` to `git@github.com:org/repo.git`. `local-dir` is the URL basename without
   `.git`; if two collide, prefix with the org.
3. Fetch the inflate script into the repo and run it — it creates the symlink layer and
   clones every repo in parallel:
   `curl -fsSL https://raw.githubusercontent.com/luispmenezes/ai-workspace-bootstrap/main/inflate.sh -o ai-workspace/inflate.sh && chmod +x ai-workspace/inflate.sh && ./ai-workspace/inflate.sh`
   If a clone fails on a private org repo, say so precisely: GitHub answers **404, not
   403**, to an account without org access, so a permissions problem is indistinguishable
   from a typo. Tell them to check their active GitHub identity. Continue with the rest.
4. Write the scaffold files (below).
5. Do **Index**.
6. Commit everything in `ai-workspace/` as `feat: bootstrap workspace`. If git has no
   `user.name`/`user.email`, say so and skip rather than inventing one.
7. Offer **Publish**. Report the tree, whatever failed, and the other modes.

## Add

Append to the manifest, skipping URLs already listed, then `./ai-workspace/inflate.sh` to
clone them. Update **only** the affected entries and edges in `INDEX.md` — do not rewrite
it. Commit.

## Sync

Run `./ai-workspace/inflate.sh`; it repairs symlinks, clones what is missing and prints a
per-repo line. Then fetch every repo — one message, one call per repo — and report branch,
ahead/behind upstream, and dirty file count as a table. Flag directories in `repos/` that
are not in the manifest, and manifest lines with no checkout.

## Index

Rewrite `INDEX.md`. It is the cold-start document: a session that has read only this file
should know what the product is, how the pieces fit, and which repo to open.

Read the repos with one subagent each — **all N launched in one message**, each returning
notes for its own repo only. Re-read the first hard rule before you send it.

Establish cross-repo edges from evidence, never from names: imports of a sibling's
published package, HTTP/gRPC clients pointing at a sibling service, `docker-compose`
services, shared protos/OpenAPI/SQL schemas, CI that checks out another repo, a lockfile
entry resolving to a sibling's git URL. Anything you cannot verify, leave out.

Write **About** and **Architecture** from the READMEs, deploy/compose/CI files, and what
the user told you. If `About` still comes out vague, ask one question rather than inventing
a mission statement — a wrong architecture summary is inherited by every future session.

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

## Publish

The workspace repo stands alone, so it can be published without the checkouts. Confirm
visibility first — these repos are often private and the brief can leak internals. Name it
`ai-workspace`: inside an org the org is already in the path, so `<org>-ai-workspace` is
redundant. `gh repo create <org>/ai-workspace --private --source=ai-workspace --push`.

Then a teammate needs only:
`mkdir ws && cd ws && git clone <url> && ./ai-workspace/inflate.sh`

## Scaffold

Inside `ai-workspace/`: `mkdir -p memory plans/archive docs .claude/skills` and
`ln -s CLAUDE.md AGENTS.md; ln -s CLAUDE.md GEMINI.md`. `inflate.sh` builds the root
symlink layer — do not hand-roll it.

`.gitignore`:

````
.DS_Store
.claude/settings.local.json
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

`plans/README.md`:

````md
# Plans

One file per feature: `YYYY-MM-DD_task_name_<ticket-or-hash>.plan.md`.

`plans/` is the working set — everything here maps to open or unstarted work.
`plans/archive/` is history: once a plan's PRs merge, `git mv` it in. Fix an active plan
in place; never rewrite a landed one.

Any plan touching more than one repo must state the **landing order** in its steps. With a
shared contract between repos, order is load-bearing, not a preference.
````

Also write a `memory/workspace-layout-decision.md` recording why the repo is nested, why
the root mirrors its layout, and why the root is not a git repo — the three points at the
top of this skill. It is the first question every future session asks.

`CLAUDE.md` — the brief. Fill every section from what you actually found; drop a section
rather than pad it, and add `## Environments` / `## Access` if the repos reveal real
content for them:

````md
# <workspace> — AI workspace

## Project identity
<3-6 lines: what the product is, who uses it, what stage it is at. The thing a new
session needs before it can judge whether a change is reasonable.>

## Repository layout
Container dir, not a git repo. `ai-workspace/` holds everything durable and is a repo of
its own; the root files are symlinks into it; `repos/` holds independent checkouts.
Re-run `./ai-workspace/inflate.sh` to repair symlinks or clone new manifest entries.

| repo | owns |
| --- | --- |
| `repos/<dir>` | <one line> |

## Working agreement
- Read `INDEX.md` before searching — it says which repo owns what.
- One feature = the same branch name in every repo it touches, one commit and one PR per
  repo, PRs cross-linked. Land the dependency before the caller.
- `ai-workspace/` and each checkout are separate git repos. Never stage across them, and
  never `git add` from the container root — it is not a repo, and that is deliberate.
- Fan out across repos in one message: N calls, not N turns.
- A repo's own `CLAUDE.md` applies while you work inside it and wins on its conventions.
- Refresh `INDEX.md` after adding, removing, or reshaping a repo.

## Plans
Feature work starts as a plan in `plans/` — see `plans/README.md`. Cross-repo plans state
their landing order.

## Memory
Learned something durable that no repo records? Write it to `memory/` and index it in
`memory/MEMORY.md`. Format is documented there.

## Quality gates
<the actual commands, per repo — tests, lint, typecheck. Only ones you have verified.>

## Out of scope
<what an agent should not silently drift into: repos not in this workspace, infra changes,
schema migrations, whatever the user named.>

@INDEX.md
@memory/MEMORY.md
````
