# agent-pipeline-lab

A lab to validate a software delivery pipeline where **people and AI agents work
together**. A request made in Slack becomes a specification, a UX proposal and a technical
design, moving from agent to agent on its own. It stops for a human only when a stage is
judged complex, and the human's decision is what lets it move again.

The product used as the example is fictional: **Community Library**, a small system to
lend books to the members of a neighbourhood library.

## The idea in one minute

- **Slack is where people talk.** Someone asks for a feature in a channel, mentioning the
  Product Owner agent. Everything about that request stays in that one thread.
- **GitHub is where the state lives.** Each request (a *demand*) gets an issue, a branch
  and a draft pull request. Labels on the issue show which stage it is in.
- **Agents hand work to each other.** PO → UX → Architect. Each one writes its files to
  the demand's branch and passes the *baton* by mentioning the next agent in the thread.
- **Complex work waits for a person.** Each agent has criteria for what counts as complex
  in its own stage. When one is hit, it opens a *hold*: an issue assigned to the
  responsible human, with a dossier explaining what must be decided.
- **Closing the hold is the decision.** The human discusses, tests and decides wherever
  they prefer, then closes the issue: *completed* approves, *not planned* rejects. A
  GitHub workflow tells the waiting agent in the Slack thread, and the pipeline moves on.

## The flow

```mermaid
sequenceDiagram
    autonumber
    actor R as Requester
    participant S as Slack thread
    participant PO as PO agent
    participant UX as UX agent
    participant AR as Architect agent
    participant GH as GitHub
    actor O as Role owner (human)

    R->>S: "@PO I want …"
    S->>PO: mention
    PO->>GH: open demand issue + branch demand/<id>
    loop until the specification is solid
        PO->>S: questions (max three per message)
        R->>S: answers
    end
    PO->>GH: commit spec.feature + context.md, open draft pull request
    R->>S: "@PO agreed"

    alt stage is SIMPLE
        PO->>S: BATON ▶ @UX
    else stage is COMPLEX
        PO->>GH: open hold issue, assigned to the business owner
        PO->>S: HOLD ⏸ @BusinessOwner + issue link
        O->>GH: discuss, comment, close the issue
        GH-->>S: workflow: "@PO hold resolved: APPROVED"
        S->>PO: mention
        PO->>GH: read decision, apply adjustments
        PO->>S: BATON ▶ @UX
    end

    S->>UX: mention
    UX->>GH: commit ux.md
    Note over UX,O: same choice: BATON if simple, HOLD for the UX owner if complex
    UX->>S: BATON ▶ @Architect

    S->>AR: mention
    AR->>GH: commit architecture.md
    Note over AR,O: same choice: finish if simple, HOLD for the architecture owner if complex
    AR->>GH: label the demand stage:ready-for-dev
    AR->>S: READY FOR DEVELOPMENT
```

A hold closed as *not planned* ends the demand instead: the issue is closed as rejected,
the pull request is closed, and the Requester is told in the thread.

## What a demand looks like on GitHub

| Thing | What it is | Example |
|---|---|---|
| Demand issue | The card of the demand. Label `stage:*` shows where it is; `waiting-human` shows it is on hold. | `[demand] 2026-12-07-loan-due-reminder — E-mail reminder…` |
| Branch | Where every file of the demand is committed. | `demand/2026-12-07-loan-due-reminder` |
| Draft pull request | Everything the demand changed, in one place. Merging it closes the demand issue. | `Closes #4` |
| Hold issue | A decision waiting for a person. Assigned to the role owner; closing it releases the baton. | `[hold] … — decision needed from ux owner` |

Useful views:

- [Open demands](../../issues?q=is%3Aopen+label%3Ademand)
- [Holds waiting for a person](../../issues?q=is%3Aopen+label%3Ahold)
- [Demands ready for development](../../issues?q=is%3Aopen+label%3Astage%3Aready-for-dev)

## Stages and who decides

| Stage | Agent | Writes in `demands/<id>/` | Complex when (examples) | Human who decides |
|---|---|---|---|---|
| Specification | PO | `spec.feature` (Gherkin), `context.md` | new business concept, personal data, money, more than 8 scenarios | Business owner |
| UX/UI | UX | `ux.md` | a pattern missing from the Design System, a new screen, a destructive action | UX owner |
| Architecture | Architect | `architecture.md` | new service or dependency, breaking API change, data migration, personal data | Architecture owner |
| Development | *(next phase)* | code, on the same branch | | Code reviewer |

The exact criteria are in each agent's `SOUL.md`. When in doubt, a stage is complex.

## Rules that keep agents from looping

- An agent acts only when it is mentioned.
- One mention per message, and only to pass the baton, open a hold or ask a question.
- Never mention anyone to thank or acknowledge.
- More than two round trips between the same two agents: stop and open a hold.
- An agent never sends work back to a previous stage by itself; it opens a hold.
- Agents never change the rules or the protocol.

## Resolving a hold with your own tools

A hold does not have to be decided in the browser. Open this repository in Claude, Codex or
any coding assistant and ask it to help with the hold: [AGENTS.md](AGENTS.md) tells the
assistant where the dossier and the files are, and how to record your decision. It will
not decide for you, and it closes the issue only when you say so.

Only the person the hold is assigned to can release it. If someone else closes it, the
workflow reopens the issue and the baton stays where it was.

## What is in this repository

| Path | What |
|---|---|
| [pipeline/protocol.md](pipeline/protocol.md) | The full rules: stages, message formats, holds, anti-loop rules |
| `agents/<agent>/SOUL.md` | Role, deliverables and complexity criteria of each agent |
| `rules/` | Business, UX and architecture rules of the example product; agents must follow them |
| `demands/<id>/` | Files of each demand, on branch `demand/<id>` until its pull request is merged |
| `scripts/pipeline` | The only way agents touch GitHub and Git: open, save, stage, hold |
| `scripts/setup-agents.sh` | Wires the Hermes profiles to this repository and to Slack |
| `hermes-plugins/slack-mentions/` | Turns `@UX` into a real Slack mention, and records on each hold which thread is waiting |
| [.github/workflows/hold-closed.yml](.github/workflows/hold-closed.yml) | Tells the waiting agent in Slack when a hold is closed |
| `slack/` | Manifest of the Slack app the workflow posts with |

## How it is built

- **Agents** run on [Hermes Agent](https://hermes-agent.nousresearch.com/): one profile per
  agent, each with its own instructions (`SOUL.md`), its own model and its own Slack app.
  One gateway process serves all of them.
- **Slack**: one app per agent, connected over Socket Mode, so nothing has to be exposed
  to the internet. Agents accept messages from other agents only when mentioned.
- **GitHub**: issues, labels, branches and pull requests hold the state. One workflow
  reacts to a hold being closed and posts in the right Slack thread.
- **Secrets** (Slack tokens, the GitHub token) live outside the repository.

## Running your own

1. Install Hermes Agent and create one profile per row of `team/agents.tsv`.
2. Create one Slack app per agent, plus the notifier app from `slack/`, and invite them
   all to one channel.
3. Put the tokens in a folder outside the repository, as described at the top of
   `scripts/setup-agents.sh`, and run that script.
4. Add the notifier's bot token to the repository as the secret `SLACK_BOT_TOKEN`.
5. Start the gateway (`hermes gateway run`) and mention the PO in the channel.

## Status

This is a lab. Proven so far: the three stages, the baton between agents, holds as
issues, and the workflow waking the agent when a hold is closed. Not built yet:
development and QA agents, the rejection path under real use, and several demands running
at the same time.
