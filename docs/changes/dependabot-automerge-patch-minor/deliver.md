# Delivery account: dependabot-automerge-patch-minor

Behaviour delivered: a workflow, `.github/workflows/dependabot-automerge.yml`, enables auto-merge on a Dependabot pull request when every updated dependency is a patch or minor update. A major update, a git-SHA bump or a mixed update gets no auto-merge. The merge binds to the checked head commit and never uses `--admin`.

Evidence: the eligibility filter gives true for minor and patch, and false for major, SHA, empty and mixed input. `bundler-audit` reports no vulnerabilities, Brakeman reports no warnings, `bin/rails test` ran 1703 tests with 0 failures, and yamllint passes with one `document-start` warning.

Review: round 1 raised five findings (one dismissed, four fixed in the plan). Round 2 had no findings.

Also in the branch: `.node-version` now holds `22.21.1`, which Etienne chose when the delivery preflight blocked on the `node-` prefix.

Not done: the repository settings (auto-merge on, branch protection on `main`) and the first real run on a Dependabot pull request.
