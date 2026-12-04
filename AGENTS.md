# DevOps Agent Rules

Release engineering for the Realworld workspace. This member holds deployment and rollback procedure, the pre-release test gate, and environment notes. It does not hold application code.

## Layout

- `README.md` — entry point.
- `release/` — per-feature runbooks (deployment order, rollback, verification).
- `scripts/` — gate and migration-drill scripts that call the other members' commands.

## Conventions

1. Deployment is manual. A runbook must name the exact commands, their order, the environment variables involved and the verification steps.
2. The database migration runs before the new backend starts. Backend before frontend. Record this order explicitly.
3. Rollback: deploy the previous application versions; the additive schema may stay. The paired `down.sql` is optional and removes only reading-list data.
4. Never invent a production environment, host or credential. Read what the member READMEs document and mark unknown values as operator-supplied.
5. A pre-release gate runs the backend tests, frontend tests and e2e tests and records the result. A release is not cut until it passes.
6. Keep scripts idempotent and safe to re-run. Do not put secrets in the repository.
7. Do not edit application code in `backend/` or `frontend/`; raise a dependency instead.
