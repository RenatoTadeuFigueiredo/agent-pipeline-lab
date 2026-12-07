# Instructions for coding assistants

This repository is a delivery pipeline run by people and AI agents. Read
`pipeline/protocol.md` first.

## If you are helping a person resolve a hold

A hold is a GitHub issue labelled `hold`, assigned to that person. They must decide whether
a stage of a demand may go ahead.

1. Read the issue (`gh issue view <n> --comments`) and the files it points to: they are
   on branch `demand/<id>`, under `demands/<id>/` (`git fetch && git checkout demand/<id>`,
   or read the pull request named in the issue). Read the relevant folder under `rules/` too.
2. Help the person understand, test and discuss. Do not decide for them.
3. When they decide, write the decision and any adjustment asked for as a comment on the
   issue (`gh issue comment <n> --body "..."`), in plain, specific sentences: the agent
   will act on that text.
4. Close the issue only when the person tells you to:
   - approve: `gh issue close <n> --reason completed`
   - reject: `gh issue close <n> --reason "not planned"`

Closing the issue releases the baton. Do not edit the agents' files in `demands/<id>/`
yourself: ask for adjustments in the comment and let the agent apply them.

## Never

- Change `pipeline/` or `rules/` as part of resolving a hold.
- Commit secrets. Tokens live outside this repository.
