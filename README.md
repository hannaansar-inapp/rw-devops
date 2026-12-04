# rw-devops

Release engineering for the Realworld workspace. This member holds deployment and rollback procedure, the pre-release test gate, and environment notes. It does not hold application code.

## Layout

- `release/` — per-feature runbooks (deployment order, rollback, verification).
  - [`reading-list.md`](release/reading-list.md) — Reading list feature deployment runbook.
- `scripts/` — gate and migration-drill scripts that call the other members' commands.
  - [`migration-drill.ps1`](scripts/migration-drill.ps1) — Migration forward/down/forward drill with row-count verification.
  - [`pre-release.ps1`](scripts/pre-release.ps1) — Cross-member pre-release test gate (backend, e2e, frontend).

## Conventions

1. Deployment is manual. A runbook must name the exact commands, their order, the environment variables involved and the verification steps.
2. The database migration runs before the new backend starts. Backend before frontend. Record this order explicitly.
3. Rollback: deploy the previous application versions; the additive schema may stay. The paired `down.sql` is optional and removes only reading-list data.
4. Never invent a production environment, host or credential. Read what the member READMEs document and mark unknown values as operator-supplied.
5. A pre-release gate runs the backend tests, frontend tests and e2e tests and records the result. A release is not cut until it passes.
6. Keep scripts idempotent and safe to re-run. Do not put secrets in the repository.
7. Do not edit application code in `backend/` or `frontend/`; raise a dependency instead.

## Usage

### Pre-Release Gate

```bash
./scripts/pre-release.ps1
```

Runs backend unit tests, backend e2e (requires Docker/PostgreSQL), and frontend tests + build. Fails on first error.

### Migration Drill

```bash
./scripts/migration-drill.ps1 -DATABASE_URL "postgresql://user:pass@host:5432/dbname"
```

Applies the migration, runs `down.sql`, re-applies, and verifies existing tables are unchanged. Requires `psql` on PATH.
