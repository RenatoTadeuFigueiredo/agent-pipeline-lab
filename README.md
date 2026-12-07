# agent-pipeline-lab

A lab to validate a delivery pipeline where **people and AI agents work together**: a
request becomes a specification, a UX proposal and a technical design, moving from agent
to agent, and stopping for a human only when a stage is complex.

The product used as the example is fictional: **Community Library**, a small system to
lend books to the members of a neighbourhood library.

## How it works

1. A person asks for something in Slack, mentioning the **PO** agent.
2. The PO writes the specification in Gherkin and opens a **demand issue** here.
3. Each agent finishes its stage and passes the **baton** to the next one in the Slack thread:
   PO → UX → Architect.
4. A stage judged **complex** opens a **hold issue** assigned to the responsible human.
   The human decides wherever they like and **closes the issue**: completed approves,
   not planned rejects. A GitHub workflow then wakes the agent up in the Slack thread.
5. The demand ends **ready for development**. Development agents are the next phase.

The full rules are in [pipeline/protocol.md](pipeline/protocol.md).

## What is where

| Path | What |
|---|---|
| `pipeline/protocol.md` | The rules of the pipeline |
| `agents/<agent>/SOUL.md` | Role, deliverables and complexity criteria of each agent |
| `rules/` | Business, UX and architecture rules of the example product |
| `demands/<id>/` | Artifacts of each demand |
| `scripts/pipeline` | GitHub and Git bookkeeping used by the agents |
| `scripts/setup-agents.sh` | Wires Hermes profiles to this repository and to Slack |
| `hermes-plugins/slack-mentions/` | Real Slack mentions and hold-to-thread routing |
| `.github/workflows/hold-closed.yml` | Notifies the waiting agent when a hold is closed |

## Status of demands

- Demands: issues labelled [`demand`](../../issues?q=label%3Ademand), with a `stage:*` label.
- Waiting for a person: issues labelled [`hold`](../../issues?q=is%3Aopen+label%3Ahold).

## Stack

Agents run on [Hermes Agent](https://hermes-agent.nousresearch.com/), one profile per
agent, each with its own Slack app. Secrets (Slack tokens, GitHub token) live outside the
repository.
