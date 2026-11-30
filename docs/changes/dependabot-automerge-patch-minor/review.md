## Round 1 — 2026-11-30 08:49 UTC — d39e900

Reviewed `git diff origin/main...HEAD` after fetching origin, plus the working tree (clean at review start). No root `REVIEW.md` or `REVIEW.local.md` exists; used the default Bugs, Security, Compliance and Design passes.

- [x] Important: The `.node-version` rewrite (`node-22.21.1` → `22.21.1`, commit "Write .node-version as a bare version") is not in the plan and is unrelated to Dependabot auto-merge. The old format has been on `main` since March 2026 and nothing in CI reads the file. Playbook rule 21 forbids bundling orthogonal changes: drop the commit here and propose it on its own branch, or record in `plan.md` why this change needs it — `.node-version:1` → dismissed: Etienne chose this change in this branch when the delivery preflight blocked on the `node-` prefix; the plan now records it under Decisions
- [x] Nit: The merge runs under `GITHUB_TOKEN`, and events that token causes start no new workflow runs. The `push: branches: [main]` CI in `ci.yml` therefore never runs on an auto-merged commit. Strict protection keeps the tested tree equal to the merged tree, so the impact is low; name it in Flagged concerns as an accepted cost — `.github/workflows/dependabot-automerge.yml:43` → fixed (Sync the plan with the review findings)
- [x] Nit: Strict protection assumes "Dependabot rebases each pull request after the previous merge". Dependabot's default rebase strategy reacts to conflicts; a pull request that is only behind `main` can stay blocked with its auto-merge request pending. Confirm this during Order of work step 6, or record the manual "Update branch" fallback — `docs/changes/dependabot-automerge-patch-minor/plan.md:53` → fixed (Sync the plan with the review findings)
- [x] Nit: A `github-actions` ecosystem pull request changes files under `.github/workflows/`, and `GITHUB_TOKEN` cannot hold the `workflows` permission. Whether GitHub completes an auto-merge enabled by `github-actions[bot]` on such a pull request is unverified, and `## Proof` has no `github-actions` case. Add one check for it — `.github/workflows/dependabot-automerge.yml:43` → fixed (Sync the plan with the review findings)
- [x] Nit: The invariant says the `if:` on the merge step checks every entry of `updated-dependencies-json`. The `jq` filter in the `eligible` step does that check; the merge step's `if:` only reads its output. Reword the invariant so it names the step that enforces it — `docs/changes/dependabot-automerge-patch-minor/plan.md:99` → fixed (Sync the plan with the review findings)

### Bugs

- The `jq` eligibility filter was exercised against sample inputs: single minor → true; patch + minor → true; patch + major → false; `updateType: null` (SHA-only git gem) → false; missing key → false; empty array → false; empty string (no metadata) → false. `jq -e` exit codes do not trip `bash -e` because the pipeline sits inside `&& … ||`.
- A non-eligible pull request leaves the job green with the merge step skipped, so no red check appears on major updates.

### Security

- `pull_request_target` runs `main`'s copy of the workflow, checks out no code, and passes every event value through `env:`, so there is no expression injection.
- The job guard requires author `dependabot[bot]` and a head in this repository; the trigger filters base `main`.
- `dependabot/fetch-metadata` is pinned to a full commit SHA; the merge binds to the classified head with `--match-head-commit` and never uses `--admin`.

### Compliance

| Acceptance criterion | Proof in this diff |
| --- | --- |
| Gem 1.10.0 → 1.11.0 gets auto-merge | `eligible` filter accepts `version-update:semver-minor`; live check is Proof step 6 (post-merge) |
| Package 1.7.0 → 1.7.2 gets auto-merge | `eligible` filter accepts `version-update:semver-patch`; live check is Proof step 6 |
| 3.x → 4.x stays open | `eligible` filter rejects `semver-major` (sample run above) |
| Gem bumped by SHA gets no auto-merge | `eligible` filter rejects a null `updateType` (sample run above) |
| Failing check does not merge | Branch protection (repository setting, not in the diff); live check on #440 in Proof |
| Other authors untouched | Job `if:` on `github.event.pull_request.user.login == 'dependabot[bot]'` |
| Security update follows the same rules | Same author and same `updateType` values; no separate path in the workflow |

Configuration has no tests, so no test is named in `## Proof`; its checks run after delivery against live pull requests. No existing test was weakened, skipped or deleted.

### Design

No Ruby code, no new public methods, no queries. The glossary lists no `Avoid:` term used in the diff.

### Validation

- No Ruby, ERB or locale file changed, so RuboCop, Herb, i18n-tasks, Brakeman and the Rails suite have nothing new to check.
- `actionlint` is not installed on this machine; the workflow was not linted.

## Round 2 — 2026-11-30 — 90bd1e6

Reviewed `git diff origin/main...HEAD` after fetching origin, plus the working tree (only this `review.md` untracked). No root `REVIEW.md` or `REVIEW.local.md` exists; used the default Bugs, Security, Compliance and Design passes. Since round 1, only `plan.md` changed (commit `90bd1e6`).

No findings. Every round 1 finding is closed, and each "fixed" claim matches the `plan.md` diff from `d39e900` to `90bd1e6`.

### Bugs

- The workflow is unchanged since round 1; the `jq` sample results from round 1 still hold.
- `.node-version`: no file in the repository reads it, and neither `ci.yml` (`node-version: lts/*`) nor the reusable `appkit` `rails-ci.yml` (`node-version: 24`) uses `node-version-file`. The rewrite cannot break CI.

### Security

- The `dependabot/fetch-metadata` pin `25dd0e34f4fe68f24cc83900b1fe3fe149efef98` matches the upstream `v3.1.0` tag (checked with `gh api repos/dependabot/fetch-metadata/git/ref/tags/v3.1.0`).
- No new event value reaches a `run:` block outside `env:`.

### Compliance

- The seven required check names in `## Files that change` match the job names: `ci / lint`, `ci / scan_ruby`, `ci / scan_js`, `ci / test`, `ci / system-test` (reusable workflow, `run_system_tests: true`), `Lint ERB (herb)` and `i18n normalized` (`ci.yml`).
- The `.node-version` change is now recorded under `## Decisions`.
- Acceptance criteria mapping is unchanged from round 1.

### Design

No Ruby code, no queries, no domain term.

### Validation

- No Ruby, ERB or locale file changed; RuboCop, Herb, i18n-tasks, Brakeman and the Rails suite have nothing new to check.
- `actionlint` is still not installed; the workflow was not linted.
