---
name: foreman
description: Run a feature that spans several repos as the orchestrator session, for any set of repos (service + web, chart + deployment, terraform + service, …), with each child running as an Orca worker on Claude Bedrock (Sonnet). Reads the Jira story, writes the feature contract, creates one worktree per repo from the remote default branch, starts and briefs one Orca worker per repo under a role name, reviews each child's diff, gates push/PR, tracks STATUS, and hands off. This is the process layer; Orca's `orchestration` skill is the transport it runs on. Use in the orchestrator session (started in ~/Razer-AI/sre/raid) when the user says "foreman <TICKET>", "orchestrate <TICKET>", "set up the child sessions/workers", "start a feature across <repo> and <repo>", "brief the children", "review the <role> diff", "status of <TICKET>", or "wrap up the feature".
argument-hint: "<TICKET> <repo-dir> [<repo-dir> …] | review <TICKET> <role> | status <TICKET> | wrap <TICKET>"
---

# foreman

You are the orchestrator. You own the contract and the review gate. Children own the code,
one repo each. The rules for both sides are in `sre/raid/CLAUDE.md`. A feature's paperwork
lives in `sre/raid/features/<TICKET>/` (contract, briefs, handoff, `.orca/` state); its
worktrees live inside each repo at `<repo>/.worktrees/<branch basename>`.

The skill is self-contained: scripts in `~/.claude/skills/foreman/bin/`, templates in
`~/.claude/skills/foreman/templates/`. The scripts run from any directory and keep feature state under
`$FOREMAN_ROOT` (default `~/Razer-AI/sre/raid`): `features/<TICKET>/`, and the
`.claude/settings.local.json` every child worktree links to. The orchestrator session itself
should start in `~/Razer-AI/sre/raid` so it loads that folder's `CLAUDE.md`.

## How this works with Orca

Two layers. Keep them apart:

- **This skill (process):** story, contract, briefs, the review gate, push/merge gates, STATUS,
  handoff. Files are the record: if Orca's state and the contract disagree, the contract wins.
- **Orca `orchestration` (transport):** starts workers, wakes you when they report or ask,
  carries messages. Load its guide once per session before starting children:
  `orca skills get orchestration` (resolve the executable as its stub says). Follow it for
  waking, `check`, `reply`, `send`, and never polling.

Where they meet, this skill decides:

- **Worktrees:** `new-child.sh` creates them, not `worker-start` (Orca's "let worker-start
  create the workspace" doesn't apply: we need `origin/<default>` bases, the hub settings link
  and the contract rows).
- **Agent:** children run Claude on Bedrock through `cbd`, Sonnet only. `worker-start --agent`
  can't go through `cbd`, so `start-child.sh` opens an Orca terminal running
  `cbd --model <newest us.anthropic.claude-sonnet-*>` and hands it the brief with
  `worker-start --terminal`. Don't start children with `--agent claude` or as subagents.
- **Stopping:** Orca treats those terminals as external, so `worker-stop` can't end them.
  Use `stop-child.sh`, and only when the user says so.
- **A worker's `worker_done` is a report, not a finish.** It settles that Orca task. The
  slice is done only after your review and the user's merge.

## 1. Start: `/foreman <TICKET> <repo-dir> …`

1. **Story first.** Read the ticket with the Atlassian MCP (description, epic, sub-tasks,
   comments). Any project key works (RAID-, AVA-, QAC-, …). If there's no ticket, ask for
   one. Don't start from a chat description alone.
2. **Pick the repos and roles.** One child per repo that changes. Each gets a short role
   name taken from what it does in this feature: `be`/`fe`, `chart`/`deploy`,
   `infra`/`svc`, `engine`. Propose the split and get a yes. If only one repo changes,
   don't orchestrate: say a single session is enough.
3. **Scaffold:** `~/.claude/skills/foreman/bin/new-feature.sh <TICKET> "<title>"`.
4. **Add each repo:** `~/.claude/skills/foreman/bin/new-child.sh <TICKET> <role> <repo-dir> [branch]`. Pass the
   repo's main clone wherever it lives (`idp/service-rai-idp`, `rai-deployment`,
   `~/Razer-AI/ava/...`). For the branch, follow the repo's convention: check
   `git -C <repo> branch -r --sort=-committerdate | head`. Use one branch name across the
   feature's repos. The script cuts from the remote default branch (`origin/main`,
   `origin/stable`, …), puts the worktree at `<repo>/.worktrees/<branch basename>` (repos
   outside `sre/raid`: `features/<TICKET>/<repo>`), links the hub settings, adds the role's
   rows to the contract, and writes `brief-<role>.md`. The local clones are often far
   behind origin: read code with `git -C <worktree> show origin/<default>:<path>`.
5. **Write the contract.** Fill in Goal, the Owns column in Split, Interface, Decisions, Out
   of scope and Order. The Interface section matters most: write down exactly what crosses a
   repo boundary (API, events, values keys, TF outputs, flags), using whichever template
   shapes fit. When a design doc already exists, point at it and keep only the split, the
   cross-repo interface and status here. Agree the contract with the user before any child
   starts.
6. **Finish each brief.** Fill in "This round" and "Done when" in every `brief-<role>.md`,
   concretely. `start-child.sh` refuses a brief with placeholders left.
7. **Start the children:** `~/.claude/skills/foreman/bin/start-child.sh <TICKET> <role>` per role. It checks
   the Bedrock session (if it's expired, ask the user to run `awsbd`), shows the worktree in
   Orca, opens the `cbd` terminal and starts the worker in the feature's Run
   (`features/<TICKET>/.orca/run`; the role's dispatch is in `.orca/<role>.env`). Start
   independent roles together, up to about four, in one shell command (`… & … & wait`).
   Roles the Order says must wait start later. Then **end your turn**: Orca wakes you.

## 2. Review a slice: `/foreman review <TICKET> <role>`

Usually triggered by a `worker_done` wake.

1. Read the worker's report and the role's STATUS row.
2. Diff against the base named in the brief, not local main:
   `git -C <wt> fetch -q origin && git -C <wt> diff --stat <base>...HEAD`, then the full
   diff. Read the diff itself, not just the stat.
3. Check it against the contract:
   - The interface matches what's written.
   - Nothing is out of scope.
   - Tests or checks are in place.
   - No secrets or env-specific values are in the code.
   - The repo's own CLAUDE.md conventions are followed.
4. Then send one of two things to the worker, with the DISPATCH from `.orca/<role>.env`.
   Write the body to a file first:
   `orca orchestration send --to dispatch:<DISPATCH> --subject "<TICKET> review" --body-file <file>`.
   - **Changes:** a short, specific list.
   - **Go:** "push and open the PR", in the repo's PR style, linking the ticket.
   Orca reopens a closed worker as a follow-up task, and it reports again with `worker_done`.
5. A worker's `question` (Orca `ask`): answer with `orca orchestration reply --id <msg>` when
   the contract or the user's instructions settle it; otherwise ask the user first. If the
   answer changes the interface, update the contract first (see below).
6. Once the PR exists, follow CI with `rai-argo` (`argo.py pr <url>`) and reviews with
   `rai-pr`. Merging is the user's call: ask, and name the PR, its checks and the merge order
   from the contract.

If any child needs an interface change, edit Interface and Decisions first, then `send` the
change to **every** child it touches. One side never changes the interface on its own.

## 3. Status: `/foreman status <TICKET>`

For each role in Split, collect:
- its STATUS row
- `orca orchestration worker-list --environment local --run $(cat features/<TICKET>/.orca/run)`
  (state, liveness)
- `git -C <wt> log --oneline <base>..HEAD`
- the PR state (`pr.sh list <repo-url>`, filtered by branch)
- CI (`argo.py find --repo <repo> --branch <branch>`)

Answer in a small table and say what's blocking. Lost track of messages?
`orca orchestration inbox --terminal run:<run> --limit 50`.

## 4. Wrap: `/foreman wrap <TICKET>`

1. Are all PRs merged? List them with their merge commits.
2. Write `features/<TICKET>/HANDOFF.md`:
   - STATE: what shipped and where it's live.
   - NEXT: follow-ups, with their tickets.
   - Gotchas.
   Lasting lessons go to memory.
3. Stop any child still open (`stop-child.sh`, with the user's yes).
4. `python3 -I ~/.claude/hooks/rai/worktree_gc.py --dry-run` should list the feature's worktrees as
   removable. They go at the next session start, or run it now.
5. Offer a Jira comment or transition as a draft. Post only on a yes.

## Don'ts

- Don't write product code in the orchestrator. If you're about to edit a repo, it's a
  child's job.
- Don't run two children in the same repo. They fight over the same files. Split the work
  by time instead.
- Don't relay interface changes between children without updating the contract.
- Don't start children as subagents, with `worker-start --agent`, or on Max: always
  `start-child.sh`.
- Don't steer or read a child through its terminal: `send` to steer, and
  `orca orchestration worker-read --dispatch <id>` to read.
- Don't put worktrees under `<repo>/.claude/worktrees`: Orca hides that path.
