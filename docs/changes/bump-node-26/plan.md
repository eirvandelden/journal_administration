# Plan: Pin Node 26 locally

Author: Etienne van Delden. Status: accepted (2026-12-01). Type: chore. Delivery: step-by-step.

## Problem

The repository pins Node 22.21.1 in `.node-version`, so local development runs an old Node. CI already uses `lts/*`.

## Proposed outcome

Local development in this repository runs Node 26, the current stable release, from the Homebrew install that chnode links as `~/.nodes/node-26`.

## Affected users and systems

Etienne's local shell through chnode. CI is unaffected.

## Constraints

The Homebrew Node install and the `~/.nodes/node-26` link already exist, made outside this change. This change does not touch them.

## In scope

Set `.node-version` to `26`.

## Out of scope

Installing or upgrading Node, `~/.node-version`, older Node versions, CI workflow files, dependency changes.

## Acceptance criteria

- In this repository, `node -v` prints a v26 version.
- `npm install`, eslint and the herb linter pass under Node 26.
- `bin/rails test` passes under Node 26.

## Decisions

- Move to Node 26 only, via brew — user chose the latest stable and brew for patch updates.

## Open questions

None.

## Design

### Domain terms

Not affected: no domain terms.

### Diagrams

Not affected: one config line changes.

### Signatures

Not affected: no Ruby code changes.

Not checked: configuration change, no signatures.

### Complexity

Not affected: no runtime path changes.

### Invariants

Not affected: no invariants.

### Alternatives

Pin `node-26` (full chnode dir name) or `26.13.1` (exact). Rejected: `26` follows brew patch updates through the link.

## Design decisions

None.

## Integration points

chnode reads `.node-version` through the dotfiles zsh hook.

## Files that change

`.node-version` — `22.21.1` becomes `26`.

## Order of work

1. Change `.node-version` to `26`.
2. Run the checks under Node 26.

## Risks

A dependency or lint tool may break under Node 26. Then stop and report.

## Proof

- Node 26 active → check: `cd <worktree> && node -v`
- Tooling works → check: `npm install && npx eslint . && npx @herb-tools/linter app/views/`
- Suite green → check: `bin/rails test`

---
Domain skills applied: None.
