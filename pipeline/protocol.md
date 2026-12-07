# Pipeline protocol

Applies to every agent and every person. Each `SOUL.md` points here.

## 1. One demand: one thread, one issue, one branch

- A demand starts as **one message in the Slack channel**, written by the Requester and
  mentioning `@PO`.
- Everything about the demand happens **in the thread of that message**.
- The PO gives the demand an id, `YYYY-MM-DD-short-slug`, and runs `scripts/pipeline open`.
  That opens the **demand issue** on GitHub and creates the **branch** `demand/<id>`,
  checked out in its own folder, `work/<id>/`.
- Everything the demand produces — specification, UX, architecture and later the code —
  is committed to that branch, never to `main`. The first save opens a **draft pull
  request** that closes the issue when merged.
- GitHub is the source of truth for status. Slack is where people talk.

### Where files are

| What | Path, from the repository root | Branch |
|---|---|---|
| Rules and protocol (read only) | `rules/`, `pipeline/` | `main` |
| Files of a demand | `work/<id>/demands/<id>/` | `demand/<id>` |

Below, `demands/<id>/` always means `work/<id>/demands/<id>/`. Never write a demand's
files anywhere else, and never switch branches by hand.

## 2. Stages

| Stage | Owner | Input | Output in `demands/<id>/` | Label on the demand issue |
|---|---|---|---|---|
| 1. Specification | PO | Requester's ask | `spec.feature` (Gherkin) + `context.md` | `stage:spec` |
| 2. UX/UI | UX | Specification | `ux.md` | `stage:ux` |
| 3. Architecture | Architect | Specification + UX | `architecture.md` | `stage:architecture` |
| 4. Development | Dev agents (phase 2) | All of the above | code + pull request | `stage:ready-for-dev` |

In this lab the pipeline ends after stage 3, with the demand marked **READY FOR DEVELOPMENT**.

## 3. SIMPLE or COMPLEX

Each agent classifies **its own part** of the demand using the criteria in its `SOUL.md`.

- **SIMPLE**: the agent finishes the stage and passes the baton by itself.
- **COMPLEX**: the agent finishes its analysis, **does not pass the baton**, and opens a
  HOLD for the responsible human. It waits for the decision.

When in doubt, it is COMPLEX.

## 4. The helper script

All GitHub and Git bookkeeping goes through `scripts/pipeline`, always run from the
repository root. Never call `gh`, `git commit`, `git checkout` or `git push` by hand.

| Command | When |
|---|---|
| `scripts/pipeline open <id> "<title>"` | PO, once: opens the issue, the branch and `work/<id>/` |
| `scripts/pipeline workdir <id>` | every other agent, first thing when it receives the demand: makes sure `work/<id>/` is there and up to date, and lists the files |
| `scripts/pipeline save <id> "<message>"` | after writing or changing files: commits and pushes the branch (and opens the draft pull request the first time) |
| `scripts/pipeline stage <id> <ux\|architecture\|ready-for-dev\|rejected>` | right before passing the baton |
| `scripts/pipeline hold <id> <role> <file.md>` | to open a HOLD; prints the issue URL |
| `scripts/pipeline hold-result <issue-number>` | when a HOLD comes back; prints decision and comments |

## 5. Passing the baton

When a stage is done (SIMPLE, or COMPLEX with the HOLD approved), the agent runs `save`
and `stage`, then posts **one message** in the thread:

```
BATON ▶ @<next agent>
Demand: <id>
Stage done: <stage> — classification: SIMPLE | COMPLEX (approved in hold #<n>)
Summary: <up to 5 lines on what was decided>
Artifacts: demands/<id>/<file>
Watch out for: <what the next agent must look at, or "nothing">
```

## 6. Hold on a human

When the stage is COMPLEX the agent:

1. Writes the dossier to `demands/<id>/hold-<stage>.md`: the decision needed, why it is
   complex, what was analysed, the options, what to test or check. When the stage has a
   diagram, the dossier repeats the one that shows what is being decided, so the owner
   can read the decision in the issue without opening another file.
2. Runs `save`, then `scripts/pipeline hold <id> <role> work/<id>/demands/<id>/hold-<stage>.md`.
3. Posts **one message** in the thread, including the issue URL printed by the script:

```
HOLD ⏸ @<RoleOwner>
Demand: <id>
Stage: <stage> — classification: COMPLEX
Reason: <which complexity criterion was hit>
Decision needed: <one objective question>
Issue: <URL>
```

The human works wherever they prefer (GitHub, Claude, Codex, any tool that can read the
repository and the issue), records what was decided as comments on the issue, and
**closes the issue**:

- **Closed as completed** = APPROVED. Comments may ask for adjustments.
- **Closed as not planned** = REJECTED.

Closing the issue notifies the agent in the Slack thread. The agent then runs
`scripts/pipeline hold-result <n>` and:

- APPROVED: applies any adjustment asked in the comments, then passes the baton (section 5).
- REJECTED: runs `scripts/pipeline stage <id> rejected` and tells the Requester in the
  thread, without mentioning anyone.

Only the person the hold is assigned to can release it.

## 7. Anti-loop rules (mandatory)

1. An agent acts only when it is **mentioned**.
2. An agent mentions **at most one recipient per message**, and only in BATON, HOLD or
   QUESTION messages.
3. **Never** mention anyone to thank, acknowledge or say goodbye.
4. A doubt for another agent: one message `QUESTION ▶ @<agent>` with an objective question.
   The one who answers does **not** mention back with a new question.
5. More than **two** round trips between the same two agents on the same demand: stop and
   open a HOLD.
6. An agent never sends the baton back to a previous stage by itself. If the previous
   stage looks wrong, open a HOLD explaining why.
7. Agents never change files under `rules/` or `pipeline/`. A rule that looks wrong or
   missing is a reason for a HOLD.

## 8. Diagrams

UX and architecture are shown, not only described. Diagrams are written in Mermaid, inside
the markdown file, in a fenced block that starts with ```` ```mermaid ````. GitHub draws
them in files, issues and pull requests, so there is nothing to host and the diagram is
versioned with the demand.

- One idea per diagram. Up to about 15 nodes; split it if it grows.
- Put every label in double quotes, e.g. `A["Loans list"] --> B["Filter: overdue"]`.
  Unquoted parentheses, colons and slashes break the drawing.
- Mark what the demand adds or changes, e.g. with a `(new)` suffix in the label.
- A diagram never replaces the text: the scenarios, contracts and tasks still go in words.

## 9. Files

Each agent writes only the files of its own stage, inside `work/<id>/demands/<id>/`.
In BATON and HOLD messages, cite files as `demands/<id>/<file>` on branch `demand/<id>`.
