# Bro Trainer AGENTS.md (repo scope)

This repo is designed for parallel agent execution.

## Ownership
- `server/*`: only server agent edits.
- `android/*`: only android agent edits.
- `macos/*`: only macos agent edits.
- `docs/contracts/*`: shared API contracts; edit only when changing cross-platform interfaces.
- `status/*.md`: each agent updates only its own file; all agents may update `status/board.md`.

## Required docs updates
- Behavior changes: update `docs/RUNBOOK.md`.
- Architecture or boundaries: update `docs/ARCHITECTURE.md` and `docs/PROJECT_MAP.md`.
- API changes: update `docs/contracts/api-v1.md`.

## Verification contract
- Cross-project verification: `./scripts/verify_all.sh`
- Backend quick verification: `./scripts/verify.sh`
- CI entrypoint: `./scripts/ci.sh`

## Rules
- Keep diffs small and scoped to ownership.
- No broad formatting of unrelated files.
- Never commit secrets.
