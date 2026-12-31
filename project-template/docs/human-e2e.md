# Human-like real E2E gate (mandatory)

No delivery to the owner before this gate passes. The owner is never the tester.
CI green, unit tests or "it compiles" are not enough.

## Who runs it
An independent agent/framework that did not implement the change, acting as a
real user on the real artifact (deployed URL, APK on emulator/device profile,
installed app, live API), with realistic data. It verifies the expected
outcome, not just that screens load.

## Per stack
- Web/PWA: Playwright (or equivalent) against the deployed/preview URL:
  click/type/scroll as a user, assert visible values, freshness/timestamps
  and state after reload; screenshots + trace on failure.
- Android: Maestro/UI Automator/Espresso on a Pixel-profile emulator:
  install over previous version, grant/deny permissions, run the main voice/
  touch flows, assert no overlay blocking and state survives restart.
- Desktop/CLI/API: black-box run of the shipped launcher/binary/container
  with sample real-world input; assert output files/responses and logs.

## Evidence required in PR/delivery
Scenario list, environment, timestamps, screenshots/video/trace or logs,
asserted values (e.g. data age, totals reconciled to source), pass/fail.
Stale data, silent no-op refresh or unverified visual change = FAIL.

## On failure
Block delivery/merge claim, file the exact failure, add a permanent
regression scenario, fix, rerun the whole gate. Stop after 2 failed rounds
and escalate with evidence instead of handing it to the owner.

## Template auto-detect (scripts/human-e2e.sh)
First match wins: `e2e/human-e2e.{sh,mjs,py}` project scenarios (must
leave fresh evidence in `e2e-artifacts/`) > Playwright config >
`npm run test:e2e|e2e` > Android `connectedDebugAndroidTest` on one
booted emulator > `HUMAN_E2E_URL`/`index.html` black-box fetch twice
asserting HTTP 200, non-empty stable title and optional
`HUMAN_E2E_EXPECT` visible text. No artifact = FAIL, never stub-pass.
Web/Android projects should still add custom scenarios asserting real
values/screenshots; auto-detect is the floor, not the ceiling.
