<p align="center">
  <img alt="agent-pipeline-lab" src="docs/images/logo.svg" width="120">
</p>

<h1 align="center">agent-pipeline-lab</h1>
<p align="center"><b>A delivery pipeline run by people and AI agents</b><br>Ask in Slack. Agents write the spec, the UX and the architecture. Humans decide only what is complex, by closing a GitHub issue.</p>

<p align="center">
  <img src="https://img.shields.io/badge/status-lab-orange" alt="Status: lab">
  <img src="https://img.shields.io/badge/agents-Hermes%20Agent-7c8cff" alt="Hermes Agent">
  <img src="https://img.shields.io/badge/chat-Slack-4A154B?logo=slack&logoColor=white" alt="Slack">
  <img src="https://img.shields.io/badge/state-GitHub%20Issues%20%2B%20Actions-181717?logo=github" alt="GitHub Issues and Actions">
</p>

<p align="center">
  <a href="#how-it-works">How it works</a> ·
  <a href="#features">Features</a> ·
  <a href="#a-real-run">A real run</a> ·
  <a href="#quickstart">Quickstart</a> ·
  <a href="#repository-layout">Layout</a> ·
  <a href="pipeline/protocol.md">Protocol</a>
</p>

---

<p align="center">
  <img src="docs/images/overview.svg" alt="A request moves from the requester to the PO, UX and Architect agents; a complex stage waits for a human who closes a GitHub issue" width="900">
</p>

> *A business analyst asks for a feature. A Product Owner agent goes back and forth with
> them until the specification is solid. Then it flows through UX, architecture and
> development. Simple work passes by itself; complex work stops on the human responsible
> for that stage. If nothing stops it, the feature shows up ready to be tested by whoever
> asked for it.*
>
> *This repository is where that idea is being tested, end to end, on a fictional product:
> **Community Library**, a small system to lend books to the members of a neighbourhood
> library.*

## How it works

Slack is where people talk. GitHub is where the state lives.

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

## Features

### One thread per demand

A demand starts as one Slack message mentioning the PO. Everything about it happens in
that thread: questions, agreement, batons, holds. Nobody has to learn a new tool to ask
for something.

### Agents hand work to each other

Each agent finishes its stage, commits its files and passes the **baton** by mentioning the
next one: PO → UX → Architect. A small gateway plugin turns `@UX` into a real Slack
mention, so the handoff does not depend on the model getting an ID right.

### Complex work waits for a person

Each agent has explicit criteria for what is complex *in its own stage*. When one is hit,
it writes a dossier and opens a **hold**: a GitHub issue assigned to the responsible human.

| Stage | Agent | Writes | Complex when (examples) | Who decides |
|---|---|---|---|---|
| Specification | PO | `spec.feature`, `context.md` | new business concept, personal data, money, more than 8 scenarios | Business owner |
| UX/UI | UX | `ux.md` | a pattern missing from the Design System, a new screen, a destructive action | UX owner |
| Architecture | Architect | `architecture.md` | new service or dependency, breaking API change, data migration, personal data | Architecture owner |
| Development | *next phase* | code, on the same branch | | Code reviewer |

When in doubt, a stage is complex.

### Closing the issue is the decision

The owner discusses and tests for as long as needed, then closes the hold:

- **Closed as completed** approves. Comments may ask for adjustments; the agent applies
  them before moving on.
- **Closed as not planned** rejects the demand.

A GitHub workflow then tells the waiting agent, in the right Slack thread. Only the person
the hold is assigned to can release it: if anyone else closes it, the workflow reopens it.

### Decide with the tool you like

A hold does not have to be resolved in the browser. Open this repository in Claude, Codex
or any coding assistant and ask for help with the hold. [AGENTS.md](AGENTS.md) tells the
assistant where the dossier is and how to record your decision. It will not decide for
you, and it closes the issue only when you say so.

### One branch per demand

Opening a demand creates an issue, a branch `demand/<id>` and, on the first commit, a
draft pull request that closes the issue when merged. Specification, UX, architecture and
later the code live together on that branch, each demand in its own working folder, so
several can run at once and `main` only receives what was finished.

### Shown, not only described

UX and architecture come with Mermaid diagrams inside the markdown itself: the flow
between screens, the components touched, the main sequence. GitHub draws them in files,
issues and pull requests, so whoever decides a hold sees the picture right where the
decision is made, with nothing to host.

### Status you can read at a glance

- [Open demands](../../issues?q=is%3Aopen+label%3Ademand), each with a `stage:*` label
- [Holds waiting for a person](../../issues?q=is%3Aopen+label%3Ahold)
- [Demands ready for development](../../issues?q=is%3Aopen+label%3Astage%3Aready-for-dev)

### Built not to loop

- An agent acts only when it is mentioned.
- One mention per message, and only to pass the baton, open a hold or ask a question.
- Never a mention to thank or acknowledge.
- More than two round trips between the same two agents: stop and open a hold.
- An agent never sends work back to a previous stage by itself, and never changes the rules.

### A model and an owner per agent

Each agent is a separate profile with its own instructions, its own model and its own
Slack identity, so the PO can run on one model and the Architect on another, and each
stage can answer to a different person.

## A real run

The demand *"members should receive an e-mail reminder two days before a loan is due"*
went through the whole pipeline. All three stages were judged complex, so it stopped three
times for a human:

| Issue | What | Outcome |
|---|---|---|
| [#4](../../issues/4) | The demand | `stage:ready-for-dev` |
| [#5](../../issues/5) | Hold: business owner | approved |
| [#6](../../issues/6) | Hold: UX owner | approved, with an adjustment the agent applied |
| [#7](../../issues/7) | Hold: architecture owner | approved |

Its files are in [demands/2026-12-07-loan-due-reminder](demands/2026-12-07-loan-due-reminder):
a 13-scenario Gherkin specification, the UX of the e-mail, and an architecture with 11
tasks. That run predates the branch-per-demand change, so it was committed straight to `main`.

## Quickstart

You need [Hermes Agent](https://hermes-agent.nousresearch.com/), a Slack workspace where
you can create apps, and a fork of this repository.

1. **Profiles.** Create one Hermes profile per row of [team/agents.tsv](team/agents.tsv).
2. **Slack apps.** Create one app per agent with `hermes slack manifest --agent-view`, plus
   the notifier from [slack/pipeline-notifier-manifest.json](slack/pipeline-notifier-manifest.json).
   Invite them all to one channel.
3. **Secrets.** Put the tokens in a folder outside the repository, as described at the top
   of [scripts/setup-agents.sh](scripts/setup-agents.sh).
4. **Wire it up.**

   ```bash
   PIPELINE_SLACK_HUMANS=<your-member-id> PIPELINE_SLACK_CHANNEL=<channel-id> scripts/setup-agents.sh
   gh secret set SLACK_BOT_TOKEN    # the notifier's bot token
   hermes gateway run
   ```

5. **Ask for something.** In the channel: `@PO I want librarians to filter loans by overdue status`

## Repository layout

| Path | What |
|---|---|
| [pipeline/protocol.md](pipeline/protocol.md) | The full rules: stages, message formats, holds, anti-loop rules |
| `agents/<agent>/SOUL.md` | Role, deliverables and complexity criteria of each agent |
| `rules/` | Business, UX and architecture rules of the example product; agents must follow them |
| `demands/<id>/` | Files of each demand, on branch `demand/<id>` until its pull request is merged |
| `scripts/pipeline` | The only way agents touch GitHub and Git: open, save, stage, hold |
| `scripts/setup-agents.sh` | Wires the Hermes profiles to this repository and to Slack |
| `hermes-plugins/slack-mentions/` | Real Slack mentions, and a note on each hold saying which thread is waiting |
| [.github/workflows/hold-closed.yml](.github/workflows/hold-closed.yml) | Tells the waiting agent in Slack when a hold is closed |

## How it is built

- **Agents** run on Hermes Agent, one profile each, all served by one gateway process.
- **Slack** apps connect over Socket Mode, so nothing is exposed to the internet. Agents
  accept messages from other agents only when mentioned.
- **GitHub** issues, labels, branches and pull requests hold the state. One workflow reacts
  to a hold being closed.
- **Secrets** (Slack tokens, the GitHub token) live outside the repository.

## Status

This is a lab, not a product.

**Proven:** the three stages, the baton between agents, holds as issues, adjustments asked
in a hold being applied, and the workflow waking the right agent in the right thread.

**Not built or not exercised yet:** development and QA agents, the rejection path under
real use, a demand going through with no hold at all, and several demands at once.

## Acknowledgments

- [Hermes Agent](https://hermes-agent.nousresearch.com/) by Nous Research, which runs the agents.
- The first version of this lab ran on [Buzz](https://buzz.xyz/) before moving to Slack.
