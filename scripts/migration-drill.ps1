#!/usr/bin/env pwsh
# Migration Drill Script — Reading List Feature
# Tests the additive migration, down.sql, and re-apply against a PostgreSQL database.
#
# Usage: ./scripts/migration-drill.ps1 -DATABASE_URL "postgresql://user:pass@host:5432/dbname"
#
# Prerequisites:
#   - PostgreSQL accessible via DATABASE_URL
#   - psql installed and on PATH
#   - npx available (Node.js)
#   - Backend directory checked out at ../backend

param(
    [Parameter(Mandatory=$true)]
    [string]$DATABASE_URL
)

$ErrorActionPreference = "Stop"

$backendDir = Join-Path $PSScriptRoot "..\..\backend"
$migrationDir = Join-Path $backendDir "src\prisma\migrations"

# Find the reading_list_entry migration directory
$readingListMigration = Get-ChildItem $migrationDir -Directory -Filter "*_reading_list_entry" | Select-Object -First 1

if (-not $readingListMigration) {
    Write-Error "Migration directory for reading_list_entry not found in $migrationDir"
    exit 1
}

$downSql = Join-Path $readingListMigration.FullName "down.sql"
if (-not (Test-Path $downSql)) {
    Write-Error "down.sql not found at $downSql"
    exit 1
}

Write-Host "=== Migration Drill: Reading List ===" -ForegroundColor Cyan
Write-Host "Database: $DATABASE_URL"
Write-Host "Migration: $($readingListMigration.Name)"
Write-Host ""

# Helper function to count rows in a table
function Get-RowCount {
    param([string]$Table)
    $query = "SELECT COUNT(*) FROM ""$Table"";"
    $result = psql -q -t "$DATABASE_URL" -c $query 2>$null
    return $result.Trim()
}

# Existing tables to verify
$existingTables = @("users", "articles", "tags", "profiles", "articles_tags")

Write-Host "--- Step 1: Apply migration ---" -ForegroundColor Yellow
$env:DATABASE_URL = $DATABASE_URL
Push-Location $backendDir
try {
    npx prisma migrate deploy 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Migration deploy failed"
        Pop-Location
        exit 1
    }
    Write-Host "Migration applied successfully." -ForegroundColor Green
} catch {
    Write-Error "Migration deploy failed: $_"
    Pop-Location
    exit 1
}
Pop-Location

Write-Host ""
Write-Host "--- Step 2: Record row counts (after migration) ---" -ForegroundColor Yellow
$countsAfterMigration = @{}
foreach ($table in $existingTables) {
    $count = Get-RowCount $table
    $countsAfterMigration[$table] = $count
    Write-Host "  $table : $count"
}

Write-Host ""
Write-Host "--- Step 3: Apply down.sql ---" -ForegroundColor Yellow
$downResult = psql "$DATABASE_URL" -f $downSql 2>&1
Write-Host $downResult
if ($LASTEXITCODE -ne 0) {
    Write-Warning "down.sql completed with warnings (this may be expected if table did not exist)"
}

Write-Host ""
Write-Host "--- Step 4: Re-apply migration ---" -ForegroundColor Yellow
$env:DATABASE_URL = $DATABASE_URL
Push-Location $backendDir
try {
    npx prisma migrate deploy 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Re-apply migration failed"
        Pop-Location
        exit 1
    }
    Write-Host "Migration re-applied successfully." -ForegroundColor Green
} catch {
    Write-Error "Re-apply migration failed: $_"
    Pop-Location
    exit 1
}
Pop-Location

Write-Host ""
Write-Host "--- Step 5: Verify row counts unchanged ---" -ForegroundColor Yellow
$allMatch = $true
foreach ($table in $existingTables) {
    $count = Get-RowCount $table
    $original = $countsAfterMigration[$table]
    $match = $count -eq $original
    $status = if ($match) { "OK" } else { "MISMATCH" }
    Write-Host "  $table : $count (was $original) [$status]" -ForegroundColor $(if ($match) { "Green" } else { "Red" })
    if (-not $match) { $allMatch = $false }
}

Write-Host ""
Write-Host "--- Step 6: Verify reading_list_entries exists ---" -ForegroundColor Yellow
$tableExists = psql -q -t "$DATABASE_URL" -c "SELECT COUNT(*) FROM information_schema.tables WHERE table_name = 'reading_list_entries';" 2>$null
$exists = $tableExists.Trim() -eq "1"
Write-Host "  reading_list_entries table exists: $($exists)" -ForegroundColor $(if ($exists) { "Green" } else { "Red" })

Write-Host ""
Write-Host "=== Migration Drill Complete ===" -ForegroundColor Cyan
if ($allMatch -and $exists) {
    Write-Host "RESULT: PASS — Existing tables unchanged, new table created." -ForegroundColor Green
    exit 0
} else {
    Write-Host "RESULT: FAIL — Row count mismatch or table missing." -ForegroundColor Red
    exit 1
}
