# PowerShell Structure Checker for Cirvia (Windows Compatible)
$root = (Get-Item $PSScriptRoot).Parent.FullName

$required = @(
    "AGENTS.md",
    "README.md",
    "START-HERE.md",
    "backend/AGENTS.md",
    "web-admin/AGENTS.md",
    "mobile/AGENTS.md",
    "project/contracts/openapi.yaml",
    "project/docs/BOOTSTRAP.md",
    "project/docs/ARCHITECTURE.md",
    "scripts/ui_guard.py",
    "scripts/ui-allowlist.json"
)

$missing = @()
foreach ($file in $required) {
    $fullPath = Join-Path $root $file
    if (-not (Test-Path $fullPath)) {
        $missing += $file
    }
}

$allowlistPath = Join-Path $root "scripts/ui-allowlist.json"
if (Test-Path $allowlistPath) {
    try {
        Get-Content $allowlistPath -Raw | ConvertFrom-Json | Out-Null
    } catch {
        Write-Error "Invalid JSON in scripts/ui-allowlist.json: $_"
        exit 1
    }
}

if ($missing.Count -gt 0) {
    Write-Host "Missing files: $($missing -join ', ')" -ForegroundColor Red
    exit 1
} else {
    Write-Host "Architecture scaffold OK. Modular structure and files verified." -ForegroundColor Green
    exit 0
}
