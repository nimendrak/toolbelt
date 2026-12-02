# toolbelt

My personal skills and agent instructions for Claude Code, Codex and opencode. Everything here is the source copy: the global config folders only hold symlinks back to this repo, so edits made here take effect everywhere at once.

```text
toolbelt/
├── global/AGENTS.md       baseline instructions for every agent on the machine
├── global/TWIN.md         my digital twin: who I am, how I talk, how I review
├── skills/                Claude Code skills, one folder each
│   └── foreman/           orchestrate a feature that spans several repos
├── scripts/link-skills.sh symlink every skill into Claude Code and Codex
├── .githooks/             run link-skills.sh after commit, merge and checkout
└── .claude/settings.json  run link-skills.sh after Claude edits a file here
```

## Setup

Clone the repo to `~/nyk.codes/toolbelt`, since the Claude Code import below uses that path. Then link the skills and turn on the git hooks:

```sh
scripts/link-skills.sh
git config core.hooksPath .githooks
```

Point each agent at `global/AGENTS.md`. For Claude Code, add this line at the top of `~/.claude/CLAUDE.md`, which pulls the file in as an import:

```text
@~/nyk.codes/toolbelt/global/AGENTS.md
```

Codex and opencode read symlinks:

```sh
ln -s ~/nyk.codes/toolbelt/global/AGENTS.md ~/.codex/AGENTS.md
ln -s ~/nyk.codes/toolbelt/global/AGENTS.md ~/.config/opencode/AGENTS.md
```

## Adding a skill

Create `skills/<name>/SKILL.md` with `name` and `description` frontmatter. Supporting files such as `bin/`, `templates/` or `references/` sit next to it. The skill is linked into `~/.claude/skills` and `~/.codex/skills` on the next commit, or straight away when Claude creates it from inside this repo. Deleting or renaming a skill removes its old link the same way.

`link-skills.sh` never replaces a real folder or a symlink that points somewhere else; it prints a `skip` line instead. Set `CLAUDE_SKILLS_DIR` or `CODEX_SKILLS_DIR` to link somewhere else.

## Skills

**foreman** runs a feature that spans several repos from one orchestrator session. It writes a feature contract, creates one worktree per repo, starts a child agent per repo as an Orca worker, reviews each child's diff and gates the push and pull request. Its scripts keep feature state under `FOREMAN_ROOT`. It needs the `orca` CLI with Orca's `orchestration` skill, and `cbd` to run the children on Bedrock. See `skills/foreman/SKILL.md`.
