# Testing gate

No build is handed over as ready unless this gate is green.

| Layer | Covers |
|---|---|
| Unit | Pure logic, parsers, limits, regressions |
| Integration | End-to-end seams with fakes/mocks, no real user data |
| Smoke | App/service starts, main flow does not crash |
| Coverage | Reported in CI; raise per-package, no blanket theatre |

## Gate (every push/PR)
1. Build compiles.
2. Unit + integration tests pass.
3. Smoke/emulator job passes where applicable.
4. Artifacts (build, coverage, screenshots) uploaded.

A red job blocks handover. Each owner-reported failure becomes a permanent
regression test before the fix ships. Synthetic fixtures only: no real
recordings, credentials or personal data in tests.

## Fast/cheap CI
Paths-filter, dependency/AVD/Robolectric caches, concurrency cancellation, short artifact retention, Robolectric/unit first and emulator last. Enable Codespaces prebuilds for `.devcontainer`.
