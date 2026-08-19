# ai-workspace-bootstrap

A folder holding several git repos, with the shared index, docs, skills and memory that
let an agent work across all of them. One command to build it:

```sh
curl -fsSL https://raw.githubusercontent.com/luispmenezes/ai-workspace-bootstrap/main/bootstrap.sh | sh
```

The script does almost nothing: asks where, makes the folder, installs `SKILL.md` as
the `ai-workspace` skill, launches Claude. Claude does the rest — asks for your repos,
clones them in parallel, writes the scaffold, then reads every repo to write the index.

## What you get

```
my-workspace/
├── CLAUDE.md          conventions for working across repos; imports the two files below
├── AGENTS.md          symlink -> CLAUDE.md   (Codex, Jules, …)
├── GEMINI.md          symlink -> CLAUDE.md
├── INDEX.md           cold start: what the product is, the architecture, what each repo owns
├── memory/            durable cross-repo knowledge, one fact per file + an index
├── skills/            symlink -> .claude/skills, so non-Claude agents find them
├── docs/              architecture, decisions, runbooks
├── repos.txt          the manifest: <git-url> <local-dir> per line
├── .git/              this root is its own repo — tracks all of the above, not the checkouts
└── repos/             the checkouts, gitignored
```

`CLAUDE.md` imports `INDEX.md` and `memory/MEMORY.md`, so every session in the workspace
starts knowing the product, the architecture, which repo owns what, and the accumulated
gotchas. `CLAUDE.md` is the real file (its `@import` syntax is Claude-specific);
`memory/` and `skills/` are plain markdown at the root, readable by anything.

Push the root and a teammate gets the whole workspace: `git clone <root> && claude "/ai-workspace sync"`.

## The `ai-workspace` skill

| | |
| --- | --- |
| `/ai-workspace` | bootstrap, or ask what you want if already set up |
| `/ai-workspace <url\|org/repo\|path> …` | clone and add repos, update the affected part of the index |
| `/ai-workspace sync` | clone what's missing, fetch everything, report branch/ahead-behind/dirty per repo |
| `/ai-workspace index` | rewrite `INDEX.md` — one subagent per repo, in parallel |

It never pulls, checks out, stashes or resets. Your working trees are yours.

## Notes

`SKILL.md` is the whole product; `bootstrap.sh` is 25 lines of plumbing. You can skip
the script entirely — paste `SKILL.md` into any agent sitting in an empty folder, or
copy it to `.claude/skills/ai-workspace/SKILL.md` yourself.

If a session ever leaves your terminal unable to type — no echo, Ctrl-C ignored — it is
stuck in raw mode: run `stty sane` (press Ctrl-J if Enter does nothing) or open a new tab.
`bootstrap.sh` restores it on exit, but a `kill -9` can still get past that.

Run it from a real terminal. Inside an existing Claude Code session it refuses to launch a
nested one — a nested TUI takes the terminal into raw mode, which disables Ctrl-C, so it
captures the keyboard with no way to give it back. It prints the command to run instead.

`WS_DIR=~/work/acme sh bootstrap.sh` skips the prompt and prints the next command instead
of launching Claude. `WS_MD=<url>` points at your own fork of the instructions.

Self-check: `sh test.sh`.

**Why a text manifest and not git submodules.** Submodules pin commits and hand you
detached HEADs, which is exactly wrong when the point is active parallel development on
branch tips in several repos at once. `repos.txt` plus `git clone` is greppable and
editable by hand or by an agent, and needs no tooling.

**Why the instructions are markdown and not a script.** Cloning is the easy half.
Deciding what a repo owns and how it connects to its siblings is the half worth having,
and only a model can do it — so the deliverable is the prompt, versioned in the workspace
so you can re-run and edit it.
