# Project template

Starter for every new repository: agent lanes and token rules (`AGENTS.md`),
testing gate (`docs/testing.md`), mandatory human-like real E2E gate
(`docs/human-e2e.md`), CI placeholder, PR/issue templates, MIT.

## New repo
Copy this template, rename, replace the CI TODO with the stack's real
build/test commands (or call a shared reusable workflow).

## Existing repo
```bash
scripts/adopt.sh /path/to/repo
```
Copies `AGENTS.md` and `.github` templates only. Never overwrites existing
files or code; existing CI is left untouched.
