param(
  [int]$TimeoutSec = 2
)

$ErrorActionPreference = "Continue"
$RootDir = Split-Path -Parent $PSScriptRoot
. "$RootDir\scripts\platform-config.ps1"
$Platform = Get-PlatformConfig -RootDir $RootDir

$services = @(
  @{ Name = $Platform.services.backend.name; Url = $Platform.services.backend.healthUrl },
  @{ Name = $Platform.services.landing.name; Url = $Platform.services.landing.url },
  @{ Name = $Platform.services.optimizer.name; Url = $Platform.services.optimizer.url },
  @{ Name = $Platform.services.generator.name; Url = $Platform.services.generator.url },
  @{ Name = $Platform.services.jobRadar.name; Url = $Platform.services.jobRadar.healthUrl }
)

$results = @()
foreach ($svc in $services) {
  $ok = $false
  $status = "DOWN"
  $detail = ""
  try {
    $resp = Invoke-WebRequest -Uri $svc.Url -UseBasicParsing -TimeoutSec $TimeoutSec -ErrorAction Stop
    $ok = $resp.StatusCode -ge 200 -and $resp.StatusCode -lt 500
    $status = if ($ok) { "OK" } else { "BAD_STATUS" }
    $detail = "HTTP $($resp.StatusCode)"
  } catch {
    $detail = $_.Exception.Message
  }
  $results += [PSCustomObject]@{ Name = $svc.Name; Url = $svc.Url; Status = $status; Detail = $detail }
}

$results | Format-Table -AutoSize

if ($results.Status -contains "DOWN" -or $results.Status -contains "BAD_STATUS") {
  exit 1
}
exit 0
