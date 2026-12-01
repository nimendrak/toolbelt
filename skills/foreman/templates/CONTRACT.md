# {{TICKET}} — {{TITLE}}

Story: https://razersw.atlassian.net/browse/{{TICKET}}
The orchestrator owns this file. Each child edits only its own STATUS row.

## Goal

<two or three sentences: what someone gets when this ships>

## Split

One row per repo that changes. Add rows with `new-child.sh`, which fills its row in here.

| Role | Repo | Worktree | Branch | Owns |
|---|---|---|---|---|
<!-- split-rows -->

## Interface

What the children build against, across repo boundaries. Change it here first, then tell
every child it affects. Use the shape that fits the work, for example:

- **HTTP API:** `<METHOD> /path → 200 { field: type }`, errors `{ code, message, hint }`
- **Events / queues:** topic, payload schema, who produces it, who consumes it
- **Config / values:** Helm values keys, env vars, feature flags, and who creates each one
- **Infra outputs:** Terraform outputs, SSM/Secrets Manager names, IAM role ARNs
- **Shared files:** schemas, generated clients, migrations: who owns them, who reads them

```
<the concrete interface>
```

## Decisions

- <decision>: <why> (<date>)

## Out of scope

- <what this feature explicitly doesn't do>

## Order

1. <role>: <slice> → orchestrator review → push + PR
2. <role>: <slice> (against a stub or mock of the interface until the other side's PR is up)
3. Merge order and deploy notes: <which PR merges first, and any flags to flip>

## STATUS

| Role | State | Last commit | PR | Open questions |
|---|---|---|---|---|
<!-- status-rows -->
