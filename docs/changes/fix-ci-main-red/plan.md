# Plan: Fix red CI on main

Status: accepted (2026-11-30)

## Intent
CI on main fails twice. Fix both.

## Design
1. `bundle update websocket-driver` to >= 0.9.0 (GHSA-pf93-24xc-xgxc).
2. Test-support prepend overriding `execute_cdp` on Capybara's Chrome and Edge drivers so `reset!` does not send `origin: '*'` (Chrome 158 rejects it; Capybara issues #2865, #2867, #2868). Remove when Capybara ships a fix.

## Proof
- `bin/bundler-audit` passes.
- System tests pass.
- A test proves the override avoids the `'*'` origin.
