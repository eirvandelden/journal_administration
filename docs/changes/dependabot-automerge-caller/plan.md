# Plan: Call appkit's reusable Dependabot auto-merge workflow

Author: Claude. Status: accepted (2026-12-07). Type: chore. Delivery: step-by-step.

## Problem

journal_administration carries its own 36-line copy of the Dependabot auto-merge workflow, added in #443. Every appkit app now needs the same behaviour, and appkit 7.0.0 ships it as a reusable workflow. A fix to the rules must be made once in appkit, not in each app.

## Proposed outcome

`.github/workflows/dependabot-automerge.yml` is a thin caller of `eirvandelden/appkit/.github/workflows/dependabot-automerge.yml@7`. Dependabot patch and minor updates still get auto-merge enabled, major and git-SHA updates stay open, exactly as in #443.

## Affected users and systems

- Etienne, who reviews Dependabot pull requests in this repository.
- The `pull_request_target` workflow `Dependabot auto-merge`.
- appkit's reusable workflow, which this repository now depends on at the moving major tag `7`.

## Constraints

- Approved by Etienne: edit `.github/workflows/` (playbook rule 13).
- The caller keeps `merge_method: merge`, the method #443 used.
- The caller owns the trigger and the `permissions` block (`contents: write`, `pull-requests: write`), because a reusable workflow cannot widen them.
- The repository setting "Allow auto-merge" is already on, and `main` already requires seven checks. Nothing in the settings changes.

## In scope

- Replace the inline workflow with the caller.

## Out of scope

- `ci.yml`, which still calls `rails-ci.yml@main`.
- Repository settings and branch protection.
- Major updates.

## Acceptance criteria

- A Dependabot pull request that bumps one gem from 1.2.3 to 1.2.4 gets auto-merge enabled.
- A Dependabot pull request that bumps a gem from 1.x to 2.0 stays open with no auto-merge.
- A pull request from a human gets no auto-merge.

## Flagged concerns

- Auto-merge made with `GITHUB_TOKEN` starts no `push` workflow on `main`, so it does not trigger a deploy workflow. This repository has none (`ci.yml` only), so nothing is lost today. Chosen side: accept, as appkit's README records.

## Decisions

- Move to the shared workflow at `@7` — Etienne asked for the workflow to live in appkit and be supplied to each app.
- Keep `merge_method: merge` — it preserves the behaviour of #443.

## Open questions

None.

## Design

### Domain terms

Not affected: no domain terms change.

### Diagrams

Not affected: a workflow file changes, no objects.

### Signatures

Not affected: no Ruby changes.

Not checked: this change has no Ruby code.

### Complexity

Not affected: one job per Dependabot pull request, as before.

### Invariants

Not affected: the rules (patch or minor only, same-repository head, validated merge method) are enforced by the appkit workflow and tested there.

### Alternatives

Keep the inline copy. Rejected: each app would drift, and a rule fix needs five edits.

## Design decisions

None.

## Integration points

- `eirvandelden/appkit/.github/workflows/dependabot-automerge.yml@7`, released as appkit 7.0.0.

## Files that change

- `.github/workflows/dependabot-automerge.yml` — 36 lines become a 13-line caller.

## Order of work

1. Replace the file with the caller (done on branch `dependabot-automerge-caller`, commit `a251fc18`).
2. Run the checks below.
3. Review, then `deliver`.

## Risks

- The tag `7` moves with each 7.x release, so a 7.x release reaches this repository without a pull request. Appkit's rule is to add only optional inputs with defaults inside a major.
- `pull_request_target` runs with a write token. The appkit workflow checks out no pull request code and skips forks.

## Proof

- A caller exists and is valid → check: `ruby -ryaml -e 'puts YAML.load_file(".github/workflows/dependabot-automerge.yml").dig("jobs","automerge","uses")'` prints the appkit `@7` reference.
- The file lints → check: `yamllint .github/workflows/dependabot-automerge.yml` shows no error (a `document-start` warning is accepted).
- The pull request's checks stay green → check: all seven required checks pass on the pull request.
- The behaviour holds on a real Dependabot pull request → check: the first patch or minor Dependabot pull request after merge shows auto-merge enabled. This cannot be run before merge.

Test setup: none, a configuration change has no tests.

---
Domain skills applied: None.
