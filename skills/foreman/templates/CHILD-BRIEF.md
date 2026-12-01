You're the **{{ROLE}}** child session for {{TICKET}} ({{TITLE}}). You own one repo,
**{{REPO}}**, and work only in `{{WORKTREE}}` on branch `{{BRANCH}}`, which was cut from
`{{BASE}}`. The orchestrator session in `sre/raid` owns the feature.

1. Read `sre/raid/CLAUDE.md` ("Rules for children"), then the contract:
   `{{FEATURE_DIR}}/CONTRACT.md`. Your parts are the `{{ROLE}}` rows in Split, Order and
   STATUS, plus whatever in Interface your repo provides or consumes. Read the repo's own
   `CLAUDE.md` and `.claude/` knowledge too, if it has them.
2. This round: <!-- orchestrator: concrete scope for this round -->
3. Done when: <!-- orchestrator: the tests or behaviour that prove it -->
4. Don't push yet. When the slice is committed, update your STATUS row in the contract, then
   report through Orca the way your task preamble says (`worker_done`): what changed (commit),
   how you tested it, open questions. A decision the contract doesn't settle goes to the
   orchestrator as an Orca `ask`; wait for the answer instead of choosing. The orchestrator
   reviews `git diff {{BASE}}...HEAD`; review fixes and the go to push and open the PR come
   back to you as follow-up tasks.
5. Optional, if "Done when" is a command: run
   `python3 ~/.claude/hooks/rai/until_done.py on --check "<that command>"` in your worktree and
   you won't be able to stop until it passes (or it gives up and hands back).
6. Optional, once your PR is up: run
   `python3 ~/.claude/hooks/rai/pr_review_after_push.py on --session`
   so review comments on your pushes come back to you.
