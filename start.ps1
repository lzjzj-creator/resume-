param(
  [switch]$NoBackend,
  [switch]$NoFrontend
)

$Host.UI.RawUI.WindowTitle = "Resume Platform"
$RootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $RootDir
. "$RootDir\scripts\platform-config.ps1"
if (Test-Path (Join-Path $RootDir "scripts\sync-landing-config.py")) {
  python (Join-Path $RootDir "scripts\sync-landing-config.py") | Out-Host
}
$Platform = Get-PlatformConfig -RootDir $RootDir

$BackendPid = $null
$JobRadarPid = $null

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "   Resume Platform - Yi Jian Qi Dong    " -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

if (-not $NoBackend) {
  Write-Host "[1/4] Qi Dong Python Hou Duan..." -ForegroundColor Yellow

  $VenvDir = Join-Path $RootDir "backend\.venv"
  if (-not (Test-Path $VenvDir)) {
    Write-Host "  Chuang Jian Python venv..." -ForegroundColor Gray
    python -m venv $VenvDir
    Write-Host "  An Zhuang Yi Lai..." -ForegroundColor Gray
    & (Join-Path $VenvDir "Scripts\pip") install -r (Join-Path $RootDir "backend\requirements.txt") --quiet 2>&1 | Out-Null
  }

  $BackendJob = Start-Process powershell -PassThru -WindowStyle Normal -ArgumentList "-NoExit", "-File", (Join-Path $RootDir "_run_backend.ps1"), $RootDir
  $BackendPid = $BackendJob.Id
  Write-Host "  Hou Duan Chuang Kou Yi Da Kai (PID: $BackendPid)..." -ForegroundColor Gray

  Write-Host "  Deng Dai Hou Duan Jiu Xu" -NoNewline -ForegroundColor Gray
  $Ready = $false
  for ($i = 0; $i -lt 20; $i++) {
    try {
      $resp = Invoke-WebRequest -Uri $Platform.services.backend.healthUrl -UseBasicParsing -TimeoutSec 2 -ErrorAction Stop
      if ($resp.StatusCode -eq 200) { $Ready = $true; break }
    } catch {}
    Write-Host "." -NoNewline -ForegroundColor Gray
    Start-Sleep -Seconds 1
  }

  Write-Host ""
  if ($Ready) {
    Write-Host "  [OK] Python Hou Duan Jiu Xu ($($Platform.services.backend.url))" -ForegroundColor Green
  } else {
    Write-Host "  [!] Hou Duan Qi Dong Chao Shi" -ForegroundColor Yellow
  }
}

if (-not $NoBackend) {
  Write-Host "[2/4] Qi Dong Qiu Zhi Lei Da..." -ForegroundColor Yellow

  $JobRadarDir = Join-Path $RootDir "apps\job-radar"
  $VenvDir = Join-Path $RootDir "backend\.venv"
  $JobRadarApp = Join-Path $JobRadarDir "boss_app.py"

  if (-not (Test-Path $JobRadarApp)) {
    Write-Host "  [!] apps\job-radar not found; skip Job Radar." -ForegroundColor Yellow
  } else {
    Write-Host "  Jian Cha Qiu Zhi Lei Da Yi Lai..." -ForegroundColor Gray
    & (Join-Path $VenvDir "Scripts\pip") install -r (Join-Path $JobRadarDir "requirements.txt") --quiet
    if ($LASTEXITCODE -ne 0) {
      Write-Host "  [!] Job Radar dependency install failed." -ForegroundColor Red
      Write-Host "      Run manually: backend\.venv\Scripts\pip install -r apps\job-radar\requirements.txt" -ForegroundColor Yellow
    } else {
      & (Join-Path $VenvDir "Scripts\pip") install httpx numpy pymysql --quiet

      $JobRadarJob = Start-Process powershell -PassThru -WindowStyle Normal -ArgumentList "-NoExit", "-File", (Join-Path $RootDir "_run_jobradar.ps1"), $RootDir
      $JobRadarPid = $JobRadarJob.Id
      Write-Host "  Qiu Zhi Lei Da Chuang Kou Yi Da Kai (PID: $JobRadarPid)..." -ForegroundColor Gray

      Write-Host "  Deng Dai Qiu Zhi Lei Da Jiu Xu" -NoNewline -ForegroundColor Gray
      $Ready = $false
      for ($i = 0; $i -lt 30; $i++) {
        try {
          $resp = Invoke-WebRequest -Uri $Platform.services.jobRadar.healthUrl -UseBasicParsing -TimeoutSec 2 -ErrorAction Stop
          if ($resp.StatusCode -eq 200) { $Ready = $true; break }
        } catch {}
        Write-Host "." -NoNewline -ForegroundColor Gray
        Start-Sleep -Seconds 1
      }

      Write-Host ""
      if ($Ready) {
        Write-Host "  [OK] Qiu Zhi Lei Da Jiu Xu ($($Platform.services.jobRadar.url))" -ForegroundColor Green
        Write-Host "  [i] Shou Ci Shi Yong Xu Yao: python -m playwright install firefox" -ForegroundColor Cyan
      } else {
        Write-Host "  [!] Qiu Zhi Lei Da Qi Dong Chao Shi; check the Job Radar window." -ForegroundColor Yellow
      }
    }
  }
}

if (-not $NoFrontend) {
  Write-Host "[3/4] An Zhuang Qian Duan Yi Lai (Ru Xu)..." -ForegroundColor Yellow
  npm install --silent 2>$null

  Write-Host "[4/4] Bing Xing Qi Dong Suo You Qian Duan Fu Wu..." -ForegroundColor Yellow
  Write-Host ""
  Write-Host "  +---------------------+------------------+" -ForegroundColor Cyan
  Write-Host "  | Ru Kou Ye            | localhost:$($Platform.services.landing.port)   |" -ForegroundColor Cyan
  Write-Host "  | Jian Li You Hua Zhu  | localhost:$($Platform.services.optimizer.port)   |" -ForegroundColor Cyan
  Write-Host "  | Jian Li Sheng Cheng  | localhost:$($Platform.services.generator.port)   |" -ForegroundColor Cyan
  Write-Host "  | Qiu Zhi Lei Da       | localhost:$($Platform.services.jobRadar.port)   |" -ForegroundColor Cyan
  Write-Host "  +---------------------+------------------+" -ForegroundColor Cyan
  Write-Host ""
  Write-Host "An Ctrl+C Ting Zhi Suo You Fu Wu" -ForegroundColor Gray
  Write-Host ""

  npx turbo dev
}

if ($BackendPid) {
  Write-Host "Guan Bi Hou Duan Fu Wu..." -ForegroundColor Yellow
  Stop-Process -Id $BackendPid -Force -ErrorAction SilentlyContinue
  Write-Host "Hou Duan Fu Wu Yi Guan Bi" -ForegroundColor Green
}
if ($JobRadarPid) {
  Write-Host "Guan Bi Qiu Zhi Lei Da..." -ForegroundColor Yellow
  Stop-Process -Id $JobRadarPid -Force -ErrorAction SilentlyContinue
  Write-Host "Qiu Zhi Lei Da Yi Guan Bi" -ForegroundColor Green
}
