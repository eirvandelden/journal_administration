# Plan: Auto-merge Dependabot patch and minor updates

Author: Claude. Status: accepted (2026-11-30). Type: chore. Delivery: autonomous. Codex review: no.

## Problem

Every Dependabot pull request waits for a manual merge, including patch and minor bumps that pass all checks. Eight such pull requests are open now (#433 to #440).

## Proposed outcome

A Dependabot pull request for a patch or minor update merges by itself once every required check is green. A major update stays open for Etienne's review.

## Affected users and systems

Etienne, as reviewer of Dependabot pull requests. The GitHub repository `eirvandelden/journal_administration`: workflows, repository settings, branch protection on `main`.

## Constraints

- Playbook rule 13: a change to `.github/workflows/` needs approval. The request approves it.
- A repository settings change (auto-merge on, branch protection on `main`) needs approval. Etienne chose this approach. The settings calls run only after he approves each one at delivery.
- Only merge commits are allowed in the repository today, so the workflow merges with `--merge`.
- Branch protection must not block Etienne more than today: no review requirement, no admin enforcement.

## In scope

- A workflow `.github/workflows/dependabot-automerge.yml` that enables auto-merge on a Dependabot pull request when the update is patch or minor.
- Repository setting `allow_auto_merge: true`.
- Branch protection on `main` that requires the CI checks to pass.

## Out of scope

- Major updates, and git-sourced gems without a semver level (for example `rubocop-eirvandelden` by SHA): left for manual review.
- Dependabot grouping, schedule or cooldown changes in `dependabot.yml`.
- Fixing the failing `ci / system-test` check (see Flagged concerns).
- Other repositories.

## Acceptance criteria

- A Dependabot pull request that bumps a gem from 1.10.0 to 1.11.0 gets auto-merge enabled.
- A Dependabot pull request that bumps a package from 1.7.0 to 1.7.2 gets auto-merge enabled.
- A Dependabot pull request that bumps a package from 3.x to 4.x gets no auto-merge and stays open.
- A Dependabot pull request that bumps a gem by commit SHA gets no auto-merge.
- A Dependabot pull request with a failing check does not merge.
- A pull request from anyone else is untouched by the workflow.
- A Dependabot security update at patch or minor level follows the same rules as a version update.

## Flagged concerns

- `main` has no branch protection today, so enabling auto-merge would merge at once, before CI ends. Chosen side: add branch protection that requires the CI checks, so auto-merge waits for them.
- `ci / system-test` fails on #440, so #440 stays blocked. Chosen side: require it anyway, because a skipped check weakens the gate. A separate change fixes the check. Other pull requests are judged on their own results.
- `pull_request_target` runs with a write token. Chosen side: the workflow checks out no code and runs only `dependabot/fetch-metadata` and one `gh` call. It runs only when the pull request author is `dependabot[bot]`, the head is in this repository, and the base is `main`.
- Protection is a prerequisite. Chosen side: install and read back protection before the workflow reaches `main`.
- Required checks are strict (the branch must be up to date), so several green pull requests cannot merge into an untested combination. Cost: a pull request that is only behind `main` may stay blocked, because Dependabot rebases on conflict only. Fallback: `@dependabot rebase` or "Update branch" by hand; step 6 confirms the behaviour.
- The merge runs under `GITHUB_TOKEN`, so the merge starts no new workflow run. The `push` CI on `main` does not run for an auto-merged commit. Accepted: strict protection keeps the tested tree equal to the merged tree.
- Admin bypass stays available, and GitHub accepts skipped checks. The guarantee is: automation never merges while a required check is pending or failing.

## Decisions

- Enable auto-merge and protect `main` — GitHub enforces the gate for every pull request, not only Dependabot's.
- Leave git-sourced gem bumps for review — an unknown update level never merges on its own.
- Change `.node-version` to a bare `22.21.1` in this branch — Etienne chose it when the delivery preflight blocked on the `node-` prefix; it is one small separate commit.
- Deliver autonomously, no Codex review — Etienne's choice. The repository-settings step stops for his approval.

## Open questions

None.

## Design

### Domain terms

Not affected: no domain term; this is repository automation.

### Diagrams

```mermaid
sequenceDiagram
  Dependabot->>GitHub: opens pull request
  GitHub->>Workflow: pull_request_target (actor is dependabot)
  Workflow->>Metadata: fetch-metadata (update-type)
  alt patch or minor
    Workflow->>GitHub: enable auto-merge (merge commit)
    GitHub->>GitHub: waits for required checks, then merges
  else major or unknown
    Workflow-->>GitHub: nothing
  end
```

### Signatures

Not affected: no Ruby code.

Not checked: no Ruby signatures to check.

### Complexity

One short job per Dependabot pull request event. No queries.

### Invariants

- A major or unknown update level never enables auto-merge. Enforced by the `eligible` step's `jq` filter, which checks every entry in `updated-dependencies-json` (not the aggregate type) and refuses a pull request with no recognised level. The merge step's `if:` reads that result.
- The merge request binds to the classified commit: the metadata step uses the event head SHA, and the merge call passes `--match-head-commit` with it. It never uses `--admin`.
- Automation never merges while a required check is pending or failing. Enforced by branch protection on `main`; admin bypass and skipped checks stay accepted exceptions.

### Alternatives

- A workflow that merges after CI through `workflow_run`: no settings change, but it duplicates the gate in custom code. Rejected by Etienne in favour of GitHub's native gate.
- Dependabot-only branch rules: more setup, same effect. Rejected.

## Design decisions

- The merge method is `--merge`, because the repository allows only merge commits.
- The workflow also runs on `reopened` and `synchronize`, so a rebased Dependabot pull request keeps its auto-merge.

## Integration points

- The `dependabot/fetch-metadata` action, pinned to a full commit SHA.
- `gh api` for repository settings and branch protection.
- Check names from `ci.yml` and the reusable workflow `eirvandelden/appkit/.github/workflows/rails-ci.yml`.

## Files that change

- `.github/workflows/dependabot-automerge.yml` — new workflow.
- MCP tools and parity map: none change, because no UI action is added.
- Repository settings (not a file) — `allow_auto_merge`, and branch protection on `main` requiring `ci / lint`, `ci / scan_ruby`, `ci / scan_js`, `ci / test`, `ci / system-test`, `Lint ERB (herb)` and `i18n normalized`.

## Order of work

1. Write the workflow with `contents: write` and `pull-requests: write` permissions and the guards above. The merge step runs `gh pr merge --auto --merge --match-head-commit <sha>`.
2. Check the `if:` logic against sample update types, including a multi-dependency pull request and a SHA-only update. Run `actionlint` if installed.
3. Push the branch. `deliver` opens the pull request.
4. After Etienne approves, run the settings calls in this order: enable `allow_auto_merge`, then install protection (strict, no review requirement, no admin enforcement, each check bound to GitHub Actions app id 15368), then read both back with `gh api`.
5. Only then merge the pull request that adds the workflow.
6. Exercise existing pull requests #433 to #440: after the workflow is on `main`, Etienne approves a `@dependabot rebase` comment on each, which fires `synchronize` with a Dependabot-authored pull request.

## Risks

- A wrong check name in branch protection blocks all merges. Mitigation: copy names from `gh pr checks` output and verify with `gh api` on the protection endpoint.
- Protection on `main` also gates Etienne's own pull requests on the same checks. Accepted: they already run in CI.
- The `system-test` flake (the budget suggestion test fails on days an amount ends in 0) delays merges.

## Proof

- Minor and patch criteria → check: after the rebase in step 6, `gh pr view <Dependabot PR> --json autoMergeRequest` shows a request on a minor or patch pull request.
- Major and git-SHA criteria → check: the workflow run log shows the merge step skipped on such a pull request, and `autoMergeRequest` stays null.
- Failing check does not merge → check: `gh pr view 440 --json autoMergeRequest,state` shows an auto-merge request while state stays OPEN with `ci / system-test` failing. Pending checks behave the same.
- Protection is correct → check: `gh api repos/eirvandelden/journal_administration/branches/main/protection` lists the seven contexts, strict true, and app id 15368 on each.
- A `github-actions` ecosystem pull request, which changes files under `.github/workflows/` → check: on the first such pull request, `gh pr view <PR> --json autoMergeRequest,state` shows whether GitHub completes the auto-merge. If it does not, record that as a limitation and merge by hand.
- Other authors untouched → check: the author guard in the diff, and a pull request by Etienne showing the workflow job skipped.

Test setup: none; configuration has no tests.

---
Domain skills applied: dependencies.

## Critique

### Round 1 (Codex)

- Make protection a prerequisite → fixed (Order of work installs and reads back protection before the workflow merges; the call is the auto form with the merge flag)
- Check pull request identity and destination → fixed (guard on the author, same-repository head and base `main`)
- Bind the merge request to the classified commit → fixed (`--match-head-commit`, never `--admin`)
- An aggregate update type does not prove every dependency is eligible → fixed (check every entry of `updated-dependencies-json`)
- Bind required checks to their GitHub App → fixed (app id 15368 on each context)
- Choose strict or loose protection explicitly → fixed (strict, cost named in Flagged concerns)
- Narrow the invariant to what protection guarantees → fixed (invariant reworded, exceptions named)
- The Proof section does not demonstrate merge blocking → fixed (Proof now observes #440 holding an auto-merge request while open)
- Existing pull requests need an explicit activation event → fixed (`@dependabot rebase` after merge, approved by Etienne)
- One failing pull request does not block every auto-merge → fixed (Flagged concerns reworded)
