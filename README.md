# ai-workspace-bootstrap

A folder holding several git repos, plus one nested repo carrying the brief, index, plans,
memory and skills that let an agent work across all of them. Two commands to build it:

```sh
curl -fsSL https://raw.githubusercontent.com/luispmenezes/ai-workspace-bootstrap/main/bootstrap.sh | sh
```

That asks where, creates the container dir and the `ai-workspace/` repo inside it, installs
`SKILL.md` as the `ai-workspace` skill, and prints the `claude` command to paste. Claude
does the rest — asks for your repos, clones them in parallel, writes the brief and the
cold-start index, then commits.

## What you get

```
myworkspace/                 container dir, deliberately NOT a git repo
├── ai-workspace/            a real git repo — the whole brain, publishable on its own
│   ├── CLAUDE.md            the brief + working agreement; imports INDEX.md and memory
│   ├── AGENTS.md            symlink -> CLAUDE.md   (Codex, Jules, …)
│   ├── GEMINI.md            symlink -> CLAUDE.md
│   ├── INDEX.md             cold start: about, architecture, what each repo owns
│   ├── repos.txt            manifest, <git-url> <local-dir> per line
│   ├── memory/              durable facts, one per file, + MEMORY.md index
│   ├── plans/               one file per feature, archive/ for landed work
│   ├── docs/                architecture, contracts, data model, deployment
│   ├── inflate.sh           rebuilds the symlinks and clones the manifest
│   └── .claude/skills/      skills shared by every repo, incl. this one
├── CLAUDE.md -> ai-workspace/CLAUDE.md      … and the same for AGENTS.md, GEMINI.md,
├── .claude   -> ai-workspace/.claude            INDEX.md, repos.txt, memory, plans, docs
├── skills    -> ai-workspace/.claude/skills
└── repos/                   the checkouts — outside the repo, so nothing can stage them
```

Publish `ai-workspace/` on its own — private in your org is the usual choice, since the
brief describes internals. A teammate then needs only:

```sh
mkdir myworkspace && cd myworkspace
git clone <your-ai-workspace-repo>
./ai-workspace/inflate.sh
```

## Why this shape

Three parts of it are load-bearing:

- **The repo is nested in the container, not a sibling.** Relative symlinks
  (`ai-workspace/CLAUDE.md`) survive renaming or moving the container; `../ai-workspace/…`
  would not. One clone brings the whole brain.
- **The root mirrors the repo's layout** file by file rather than being a single directory
  symlink, because `CLAUDE.md`'s `@INDEX.md` and `@memory/MEMORY.md` imports resolve
  relative to the file. Mirroring makes them resolve identically whether an agent starts at
  the container root or inside the repo. (Claude Code does follow a symlinked `.claude/`
  for skill discovery — verified, not assumed.)
- **The root is not a git repo.** Everything durable is in `ai-workspace/`, and `repos/`
  holds independent checkouts. A repo at the root would either swallow them or need to
  ignore them, and it invites `git add -A` from the root.

And **a text manifest, not submodules**: submodules pin commits and hand you detached
HEADs, exactly wrong when the point is active parallel development on branch tips in
several repos at once.

## The `ai-workspace` skill

| | |
| --- | --- |
| `/ai-workspace` | bootstrap, or ask what you want if already set up |
| `/ai-workspace <url\|org/repo\|path> …` | clone and add repos, update the affected part of the index |
| `/ai-workspace sync` | repair symlinks, clone what's missing, report branch/ahead-behind/dirty |
| `/ai-workspace index` | rewrite `INDEX.md` — one subagent per repo, in parallel |
| `/ai-workspace publish` | push `ai-workspace/` as its own repo |

It never pulls, checks out, stashes or resets. Your working trees are yours.

## Notes

`SKILL.md` is the product; `bootstrap.sh` and `inflate.sh` are the plumbing. You can skip
the curl entirely — paste `SKILL.md` into any agent sitting in an empty folder, or copy it
to `.claude/skills/ai-workspace/SKILL.md` yourself.

The script prints the `claude` command rather than running it. Handing a TUI the terminal
from inside a `curl | sh` pipeline is unreliable, and when it fails it does so by taking the
keyboard with it — one extra paste is a good trade. If a session ever does leave your
terminal unable to type, `stty sane` fixes it (press Ctrl-J if Enter does nothing).

`WS_DIR=~/work/acme sh bootstrap.sh` skips the directory prompt.
`WS_MD=<url>` points at your own fork of the instructions.

Self-check: `sh test.sh` — covers the layout, the symlink layer, parallel clone,
idempotence, and that a missing checkout fails loudly. The skill's own behaviour needs a
real session.
