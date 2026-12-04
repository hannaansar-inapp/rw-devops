# Reading List — Deployment Runbook

## Prerequisites

- Operator has database access and member repositories checked out.
- `DATABASE_URL` — PostgreSQL connection string (operator-supplied).
- `JWT_SECRET` — authentication secret (operator-supplied).
- Frontend `API_ROOT` — confirm backend URL is correct (existing value, do not change unless backend moves).
- A clean PostgreSQL database is needed for the pre-release gate (DEP-003).

## Deployment Order (Strict)

1. **Apply database migration**
   ```bash
   cd backend && npx prisma migrate deploy
   ```
   The migration adds the `reading_list_entries` table. This runs **before** the new backend starts.

2. **Deploy backend**
   ```bash
   cd backend && npx nx build api
   ```
   Restart the backend service to pick up the new build and migration.

3. **Deploy frontend**
   ```bash
   cd frontend && npm run build
   ```
   Serve the new static assets. The frontend follows the backend.

## Post-Deploy Verification

### Backend endpoint check

```bash
# Without token — expect 401
curl -s -o /dev/null -w "%{http_code}" http://<backend-host>/api/articles/reading-list
# Expected: 401

# With valid JWT — expect 200
curl -s -H "Authorization: Bearer <token>" -w "%{http_code}" http://<backend-host>/api/articles/reading-list
# Expected: 200
```

### UI check

- Sign in as a reader on the frontend.
- Save an article via the bookmark toggle. Verify the label changes to "Saved" and `aria-pressed="true"`.
- Remove the article via the toggle. Verify the label changes to "Save" and `aria-pressed="false"`.
- Navigate to the reading-list view. Verify the saved article appears (or empty state when none saved).
- Confirm no errors in the browser console.

## Rollback Procedure

### Application rollback

Deploy the previous backend and frontend versions:
```bash
cd backend && git checkout <previous-commit> && npx nx build api
cd frontend && git checkout <previous-commit> && npm run build
```
Restart the backend service and serve the new frontend assets.

### Schema rollback (optional)

The additive schema may stay on rollback — existing data is not lost. To remove reading-list data only:
```bash
psql "$DATABASE_URL" -f backend/src/prisma/migrations/20261203095337_reading_list_entry/down.sql
```
This removes only the `reading_list_entries` table and its data. Existing tables (users, articles, etc.) are unaffected.

## Pre-Release Gate

Run the gate script before cutting the release:
```bash
cd devops && ./scripts/pre-release.ps1
```
The gate runs backend unit tests, backend e2e (requires Docker/PostgreSQL), and frontend tests + build. A release is not cut unless the gate passes.

See `scripts/pre-release.ps1` for details and prerequisites.
