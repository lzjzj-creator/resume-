param(
  [switch]$SkipBuild
)

$ErrorActionPreference = "Stop"
$RootDir = Split-Path -Parent $PSScriptRoot
Set-Location $RootDir

function Invoke-Step($Name, [scriptblock]$Command) {
  Write-Host "`n==> $Name" -ForegroundColor Cyan
  & $Command
  if ($null -ne $LASTEXITCODE -and $LASTEXITCODE -ne 0) {
    throw "$Name failed with exit code $LASTEXITCODE"
  }
}

Invoke-Step "PowerShell syntax" {
  foreach ($file in @("start.ps1", "_run_backend.ps1", "_run_jobradar.ps1", "scripts\health-check.ps1", "scripts\smoke.ps1", "scripts\verify.ps1")) {
    [void][scriptblock]::Create((Get-Content -Raw $file))
    Write-Host "  OK $file" -ForegroundColor DarkGray
  }
}


Invoke-Step "Control character scan" {
  $scan = @"
from pathlib import Path
paths = ['start.ps1', '_run_backend.ps1', '_run_jobradar.ps1', 'scripts/health-check.ps1', 'scripts/platform-config.ps1', 'scripts/check-env-contract.py', 'scripts/sync-landing-config.py', 'scripts/smoke.ps1', 'scripts/verify.ps1']
failed = False
for path in paths:
    data = Path(path).read_bytes()
    bad = sorted({b for b in data if b < 32 and b not in (9, 10, 13)})
    print(path, 'OK' if not bad else bad)
    failed = failed or bool(bad)
raise SystemExit(1 if failed else 0)
"@
  $scan | python -
}

Invoke-Step "Visible mojibake scan" {
  $scan = @"
from pathlib import Path
paths = [
    'apps/job-radar/boss_app.py',
    'apps/job-radar/boss_state.py',
    'scripts/platform-config.ps1',
    'config/platform.json',
    'backend/app/main.py',
    'backend/app/core/errors.py',
    'backend/app/core/logging.py',
    'backend/.env.example',
    'apps/resume-generator/.env.example',
    'apps/resume-optimizer/.env.example',
    'apps/job-radar/README.md',
    'apps/job-radar/SKILL.md',
    'apps/job-radar/SCRIPT.md',
    'apps/landing-page/index.html',
    'apps/landing-page/public/platform-config.json',
    'docs/superpowers/specs/2026-06-10-enterprise-hardening-audit.md',
    '.github/workflows/ci.yml',
    'scripts/health-check.ps1',
    'scripts/quality-gate.py',
    'scripts/check-env-contract.py',
    'scripts/sync-landing-config.py',
    'scripts/smoke.ps1',
    'scripts/verify.ps1',
    'start.ps1',
]
markers = [chr(code) for code in [
    0xFFFD,  # replacement char
    0x9225,  # ?
    0x9983,  # ?
    0x951B,  # ?
    0x9429,  # ?
    0x6D93,  # ?
    0x7EE0,  # ?
    0x93BC,  # ?
    0x59F9,  # ?
]]
failed = False
for path in paths:
    text = Path(path).read_text(encoding='utf-8-sig', errors='replace')
    hits = {repr(m): text.count(m) for m in markers if text.count(m)}
    print(path, hits or 'OK')
    failed = failed or bool(hits)
raise SystemExit(1 if failed else 0)
"@
  $scan | python -
}




Invoke-Step "Platform script contracts" {
  $rootPackage = Get-Content -Raw "package.json" | ConvertFrom-Json
  $landingPackage = Get-Content -Raw "apps\landing-page\package.json" | ConvertFrom-Json
  if ($rootPackage.scripts.prebuild -notmatch "sync:landing-config") { throw "root prebuild must sync landing config" }
  if ($rootPackage.scripts.predev -notmatch "sync:landing-config") { throw "root predev must sync landing config" }
  if ($landingPackage.scripts.prebuild -notmatch "sync:landing-config") { throw "landing prebuild must sync landing config" }
  if ($landingPackage.scripts.predev -notmatch "sync:landing-config") { throw "landing predev must sync landing config" }
  $startScript = Get-Content -Raw "start.ps1"
  if ($startScript -notmatch "sync-landing-config.py") { throw "start.ps1 must sync landing config" }
  Write-Host "  OK platform script contracts" -ForegroundColor DarkGray
}

Invoke-Step "Landing config sync" {
  python scripts\sync-landing-config.py --check
}


Invoke-Step "Environment contract" {
  python scripts\check-env-contract.py
}

Invoke-Step "Repository quality gate" {
  python scripts\quality-gate.py
}

Invoke-Step "Python compile" {
  python -m py_compile apps\job-radar\boss_state.py apps\job-radar\boss_app.py backend\app\main.py backend\app\core\errors.py backend\app\core\logging.py backend\app\db\connection.py
}

Invoke-Step "Backend pytest" {
  $env:PYTHONPATH = "$RootDir\backend"
  $env:APP_ENV = "test"
  $env:FORCE_SQLITE = "1"
  $env:DATABASE_URL = ""
  $env:SUPABASE_DATABASE_URL = ""
  $env:POSTGRES_URL = ""
  backend\.venv\Scripts\python -m pytest backend\tests -q
}

Invoke-Step "JobRadar pytest" {
  $env:PYTHONPATH = "$RootDir\apps\job-radar"
  backend\.venv\Scripts\python -m pytest apps\job-radar\tests -q -s
}

Invoke-Step "Generator vitest" {
  npm -w apps/resume-generator run test
}

if (-not $SkipBuild) {
  Invoke-Step "Frontend build" {
    npm run build
  }
}

Write-Host "`nAll verification checks passed." -ForegroundColor Green
