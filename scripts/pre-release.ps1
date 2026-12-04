#!/usr/bin/env pwsh
# Pre-Release Gate Script — Reading List Feature
# Runs backend unit tests, backend e2e, and frontend tests + build.
# Records the result and fails on the first error.
#
# Usage: ./scripts/pre-release.ps1
#
# Prerequisites:
#   - Backend directory checked out at ../backend with dependencies installed
#   - Frontend directory checked out at ../frontend with dependencies installed
#   - Docker available for backend e2e (PostgreSQL service)
#   - DATABASE_URL set for e2e tests

$ErrorActionPreference = "Stop"

$workspaceRoot = Join-Path $PSScriptRoot "..\.."
$backendDir = Join-Path $workspaceRoot "backend"
$frontendDir = Join-Path $workspaceRoot "frontend"

$timestamp = Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ"

Write-Host "=== Pre-Release Gate: Reading List ===" -ForegroundColor Cyan
Write-Host "Started: $timestamp"
Write-Host "Workspace: $workspaceRoot"
Write-Host ""

$results = @()

function Test-Stage {
    param(
        [string]$Name,
        [scriptblock]$Command
    )
    
    Write-Host "--- $Name ---" -ForegroundColor Yellow
    $start = Get-Date
    
    try {
        Invoke-Command -ScriptBlock $Command
        $duration = (Get-Date) - $start
        Write-Host "  PASS ($('{0:0.0}' -f $duration.TotalSeconds)s)" -ForegroundColor Green
        $results += [PSCustomObject]@{ Stage = $Name; Status = "PASS"; Duration = $duration.TotalSeconds }
        return $true
    } catch {
        $duration = (Get-Date) - $start
        Write-Host "  FAIL ($('{0:0.0}' -f $duration.TotalSeconds)s): $_" -ForegroundColor Red
        $results += [PSCustomObject]@{ Stage = $Name; Status = "FAIL"; Duration = $duration.TotalSeconds }
        return $false
    }
}

# Stage 1: Backend unit tests
Write-Host "Stage 1/4: Backend unit tests (npm test)" -ForegroundColor Yellow
$backendTestsPass = Test-Stage "Backend unit tests" {
    Push-Location $backendDir
    npm test
    Pop-Location
    if ($LASTEXITCODE -ne 0) { throw "Backend unit tests failed (exit $LASTEXITCODE)" }
}
if (-not $backendTestsPass) {
    Write-Host ""
    Write-Host "=== GATE FAILED: Backend unit tests ===" -ForegroundColor Red
    exit 1
}
Write-Host ""

# Stage 2: Backend e2e tests
Write-Host "Stage 2/4: Backend e2e (npx nx e2e e2e)" -ForegroundColor Yellow
Write-Host "  NOTE: Requires Docker and DATABASE_URL" -ForegroundColor Gray
$backendE2EPass = Test-Stage "Backend e2e" {
    Push-Location $backendDir
    npx nx e2e e2e
    Pop-Location
    if ($LASTEXITCODE -ne 0) { throw "Backend e2e failed (exit $LASTEXITCODE)" }
}
if (-not $backendE2EPass) {
    Write-Host ""
    Write-Host "=== GATE FAILED: Backend e2e ===" -ForegroundColor Red
    exit 1
}
Write-Host ""

# Stage 3: Frontend tests
Write-Host "Stage 3/4: Frontend tests (npm test -- --watchAll=false)" -ForegroundColor Yellow
$frontendTestsPass = Test-Stage "Frontend tests" {
    Push-Location $frontendDir
    npm test -- --watchAll=false
    Pop-Location
    if ($LASTEXITCODE -ne 0) { throw "Frontend tests failed (exit $LASTEXITCODE)" }
}
if (-not $frontendTestsPass) {
    Write-Host ""
    Write-Host "=== GATE FAILED: Frontend tests ===" -ForegroundColor Red
    exit 1
}
Write-Host ""

# Stage 4: Frontend build
Write-Host "Stage 4/4: Frontend build (npm run build)" -ForegroundColor Yellow
$frontendBuildPass = Test-Stage "Frontend build" {
    Push-Location $frontendDir
    npm run build
    Pop-Location
    if ($LASTEXITCODE -ne 0) { throw "Frontend build failed (exit $LASTEXITCODE)" }
}
if (-not $frontendBuildPass) {
    Write-Host ""
    Write-Host "=== GATE FAILED: Frontend build ===" -ForegroundColor Red
    exit 1
}
Write-Host ""

# Summary
$endTimestamp = Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ"
$totalSeconds = ($results | Measure-Object Duration -Sum).Sum

Write-Host "=== Gate Summary ===" -ForegroundColor Cyan
Write-Host "Started: $timestamp"
Write-Host "Finished: $endTimestamp"
Write-Host "Total: $('{0:0.0}' -f $totalSeconds)s"
Write-Host ""

foreach ($result in $results) {
    $icon = if ($result.Status -eq "PASS") { "[PASS]" } else { "[FAIL]" }
    Write-Host "  $($result.Stage): $($icon) ($('{0:0.0}' -f $result.Duration)s)" -ForegroundColor $(if ($result.Status -eq "PASS") { "Green" } else { "Red" })
}

Write-Host ""
if ($results.Status -contains "FAIL") {
    Write-Host "=== GATE FAILED ===" -ForegroundColor Red
    Write-Host "A release cannot be cut until the gate passes." -ForegroundColor Red
    exit 1
} else {
    Write-Host "=== GATE PASSED ===" -ForegroundColor Green
    Write-Host "Release may proceed." -ForegroundColor Green
    exit 0
}
