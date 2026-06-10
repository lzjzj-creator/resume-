param(
  [int]$TimeoutSec = 3,
  [switch]$AllowOffline
)

$ErrorActionPreference = "Continue"
$RootDir = Split-Path -Parent $PSScriptRoot
. "$RootDir\scripts\platform-config.ps1"
$Platform = Get-PlatformConfig -RootDir $RootDir

function New-SmokeResult($Name, $Url, [bool]$Required, $Status, $StatusCode, $LatencyMs, $Detail) {
  [PSCustomObject]@{
    Name = $Name
    Url = $Url
    Required = $Required
    Status = $Status
    StatusCode = $StatusCode
    LatencyMs = $LatencyMs
    Detail = $Detail
  }
}

function Test-HttpEndpoint($Name, $Url, [bool]$Required) {
  $started = Get-Date
  try {
    $resp = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec $TimeoutSec -Headers @{ "X-Request-ID" = "smoke-$([guid]::NewGuid().ToString('N'))" } -ErrorAction Stop
    $elapsed = [int]((Get-Date) - $started).TotalMilliseconds
    $status = if ($resp.StatusCode -ge 200 -and $resp.StatusCode -lt 500) { "OK" } else { "BAD_STATUS" }
    return New-SmokeResult $Name $Url $Required $status $resp.StatusCode $elapsed "HTTP $($resp.StatusCode)"
  } catch {
    $elapsed = [int]((Get-Date) - $started).TotalMilliseconds
    return New-SmokeResult $Name $Url $Required "DOWN" $null $elapsed $_.Exception.Message
  }
}


function Test-RequestIdContract($Name, $Url, [bool]$Required, [bool]$ExpectBodyRequestId) {
  $requestId = "smoke-contract-$([guid]::NewGuid().ToString('N'))"
  $started = Get-Date
  try {
    $resp = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec $TimeoutSec -Headers @{ "X-Request-ID" = $requestId } -ErrorAction Stop
    $elapsed = [int]((Get-Date) - $started).TotalMilliseconds
    $headerRequestId = $resp.Headers["X-Request-ID"]
    if ($headerRequestId -is [array]) { $headerRequestId = $headerRequestId[0] }
    $mismatches = @()
    if ($headerRequestId -ne $requestId) { $mismatches += "X-Request-ID header" }
    if ($ExpectBodyRequestId) {
      $payload = $resp.Content | ConvertFrom-Json
      if ($payload.request_id -ne $requestId) { $mismatches += "body.request_id" }
    }
    if ($mismatches.Count -gt 0) {
      return New-SmokeResult $Name $Url $Required "BAD_CONTRACT" $resp.StatusCode $elapsed ("Mismatch: " + ($mismatches -join ", "))
    }
    return New-SmokeResult $Name $Url $Required "OK" $resp.StatusCode $elapsed "Request id contract OK"
  } catch {
    $elapsed = [int]((Get-Date) - $started).TotalMilliseconds
    return New-SmokeResult $Name $Url $Required "DOWN" $null $elapsed $_.Exception.Message
  }
}

function Test-LandingLinks() {
  $url = "$($Platform.services.landing.url)/platform-config.json"
  $started = Get-Date
  try {
    $resp = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec $TimeoutSec -ErrorAction Stop
    $elapsed = [int]((Get-Date) - $started).TotalMilliseconds
    $config = $resp.Content | ConvertFrom-Json
    $expectedHealthUrl = "$($Platform.services.backend.url)/api/platform/health"
    $mismatches = @()
    if ($config.platformHealthUrl -ne $expectedHealthUrl) { $mismatches += "platformHealthUrl" }
    if ($config.services.optimizer.url -ne $Platform.services.optimizer.url) { $mismatches += "optimizer.url" }
    if ($config.services.generator.url -ne $Platform.services.generator.url) { $mismatches += "generator.url" }
    if ($config.services.radar.url -ne $Platform.services.jobRadar.url) { $mismatches += "radar.url" }
    if ($config.services.optimizer.healthKey -ne "optimizer") { $mismatches += "optimizer.healthKey" }
    if ($config.services.generator.healthKey -ne "generator") { $mismatches += "generator.healthKey" }
    if ($config.services.radar.healthKey -ne "job_radar") { $mismatches += "radar.healthKey" }
    if ($mismatches.Count -gt 0) {
      return New-SmokeResult "Landing config contract" $url $true "BAD_CONTRACT" $resp.StatusCode $elapsed ("Mismatch: " + ($mismatches -join ", "))
    }
    return New-SmokeResult "Landing config contract" $url $true "OK" $resp.StatusCode $elapsed "Runtime config matches shared platform config"
  } catch {
    $elapsed = [int]((Get-Date) - $started).TotalMilliseconds
    return New-SmokeResult "Landing config contract" $url $true "DOWN" $null $elapsed $_.Exception.Message
  }
}



function Invoke-JsonPost($Url, $Body, $RequestId) {
  return Invoke-WebRequest -Uri $Url -Method POST -UseBasicParsing -TimeoutSec $TimeoutSec -Headers @{ "X-Request-ID" = $RequestId; "Content-Type" = "application/json"; "X-Smoke-Test" = "1" } -Body ($Body | ConvertTo-Json -Depth 20) -ErrorAction Stop
}

function New-SmokeResumeDraft($RoleKeywords) {
  return @{
    personalInfo = @{ name = "Smoke Test"; email = "smoke@example.com"; phone = "13800000000"; personalWebsite = ""; location = "Shanghai" }
    targetRole = @{ roleName = "Frontend Intern"; targetCompany = "Example Tech"; city = "Shanghai"; jobDescription = "Build Vue and React pages, integrate APIs, and improve frontend performance." }
    education = @(@{ id = "edu-smoke"; school = "Fudan University"; major = "Software Engineering"; degree = "Bachelor"; graduationYear = "2027"; gpa = "3.7/4.0" })
    experiences = @(
      @{ id = "exp-campus"; kind = "campus"; category = "project"; name = "Campus Career Platform"; role = "Frontend Lead"; timeframe = "2025.03-2025.06"; responsibility = "Built resume forms and job matching pages"; tools = "Vue, TypeScript"; result = "Completed the core workflow" },
      @{ id = "exp-social"; kind = "social"; category = "internship"; name = "Internet Product Internship"; role = "Frontend Intern"; timeframe = "2025.07-2025.09"; responsibility = "Built components and integrated APIs"; tools = "React, REST API"; result = "Delivered 3 business components" }
    )
    skills = @{ skillTags = @("TypeScript", "Vue", "React"); certificates = "CET-6"; languages = "English"; extraNotes = "Git collaboration" }
    summary = ""
    roleKeywords = $RoleKeywords
    resumeSections = @{ summary = @{ title = "Profile"; content = "" }; education = @(); projects = @(); skills = @{ groups = @() } }
  }
}

function Test-GeneratorFlowContract() {
  $started = Get-Date
  $baseUrl = $Platform.services.generator.url
  try {
    $roleRequestId = "smoke-role-$([guid]::NewGuid().ToString('N'))"
    $roleResp = Invoke-JsonPost "$baseUrl/api/role-parse" @{ roleName = "Frontend Intern"; jobDescription = "Build Vue and React pages, integrate APIs, and improve frontend performance." } $roleRequestId
    $rolePayload = $roleResp.Content | ConvertFrom-Json
    $roleHeader = $roleResp.Headers["X-Request-ID"]
    if ($roleHeader -is [array]) { $roleHeader = $roleHeader[0] }
    $mismatches = @()
    if ($roleHeader -ne $roleRequestId) { $mismatches += "role header request id" }
    if ($rolePayload.request_id -ne $roleRequestId) { $mismatches += "role body request_id" }
    if (-not $rolePayload.PSObject.Properties.Name.Contains("keywords")) { $mismatches += "role keywords" }

    $generateRequestId = "smoke-generate-$([guid]::NewGuid().ToString('N'))"
    $keywords = @($rolePayload.keywords)
    $draft = New-SmokeResumeDraft $keywords
    $generateResp = Invoke-JsonPost "$baseUrl/api/resume-generate" $draft $generateRequestId
    $elapsed = [int]((Get-Date) - $started).TotalMilliseconds
    $generatePayload = $generateResp.Content | ConvertFrom-Json
    $generateHeader = $generateResp.Headers["X-Request-ID"]
    if ($generateHeader -is [array]) { $generateHeader = $generateHeader[0] }
    if ($generateHeader -ne $generateRequestId) { $mismatches += "generate header request id" }
    if ($generatePayload.request_id -ne $generateRequestId) { $mismatches += "generate body request_id" }
    if (-not $generatePayload.resumeSections -or -not $generatePayload.targetRole) { $mismatches += "generated draft shape" }
    if ($generatePayload.targetRole.roleName -ne "Frontend Intern") { $mismatches += "target role preserved" }

    if ($mismatches.Count -gt 0) {
      return New-SmokeResult "Generator flow contract" "$baseUrl/api/role-parse -> /api/resume-generate" $true "BAD_CONTRACT" $generateResp.StatusCode $elapsed ("Mismatch: " + ($mismatches -join ", "))
    }
    return New-SmokeResult "Generator flow contract" "$baseUrl/api/role-parse -> /api/resume-generate" $true "OK" $generateResp.StatusCode $elapsed "Role parse and resume generation contracts OK"
  } catch {
    $elapsed = [int]((Get-Date) - $started).TotalMilliseconds
    return New-SmokeResult "Generator flow contract" "$($Platform.services.generator.url)/api/role-parse -> /api/resume-generate" $true "DOWN" $null $elapsed $_.Exception.Message
  }
}



function Test-JobRadarUiContract() {
  $url = $Platform.services.jobRadar.url
  $started = Get-Date
  try {
    $resp = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec $TimeoutSec -Headers @{ "X-Request-ID" = "smoke-jobradar-ui-$([guid]::NewGuid().ToString('N'))" } -ErrorAction Stop
    $elapsed = [int]((Get-Date) - $started).TotalMilliseconds
    $html = [string]$resp.Content
    $expectedChineseTitle = [string]::Concat([char]0x0042, [char]0x004F, [char]0x0053, [char]0x0053, [char]0x76F4, [char]0x8058, [char]0x81EA, [char]0x52A8, [char]0x5316, [char]0x63A7, [char]0x5236, [char]0x53F0)
    $missing = @()
    foreach ($expected in @('<meta charset="UTF-8">', $expectedChineseTitle, 'Job Radar')) {
      if (-not $html.Contains($expected)) { $missing += $expected }
    }
    $mojibakeMarkers = @(
      [string]::Concat([char]0x00EF, [char]0x00BC),
      [string]([char]0x00C3),
      [string]([char]0x00C2),
      [string]([char]0xFFFD),
      ("?" * 4)
    )
    foreach ($marker in $mojibakeMarkers) {
      if ($html.Contains($marker)) { $missing += "mojibake:$marker" }
    }
    if ($missing.Count -gt 0) {
      return New-SmokeResult "JobRadar UI contract" $url $true "BAD_CONTRACT" $resp.StatusCode $elapsed ("Issue: " + ($missing -join ", "))
    }
    return New-SmokeResult "JobRadar UI contract" $url $true "OK" $resp.StatusCode $elapsed "Dashboard UI contract OK"
  } catch {
    $elapsed = [int]((Get-Date) - $started).TotalMilliseconds
    return New-SmokeResult "JobRadar UI contract" $url $true "DOWN" $null $elapsed $_.Exception.Message
  }
}

function Test-PlatformAggregateContract() {
  $url = "$($Platform.services.backend.url)/api/platform/health"
  $started = Get-Date
  try {
    $resp = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec $TimeoutSec -Headers @{ "X-Request-ID" = "smoke-platform-$([guid]::NewGuid().ToString('N'))" } -ErrorAction Stop
    $elapsed = [int]((Get-Date) - $started).TotalMilliseconds
    $payload = $resp.Content | ConvertFrom-Json
    $missing = @()
    foreach ($key in @("backend", "landing", "optimizer", "generator", "job_radar")) {
      if (-not $payload.services.PSObject.Properties.Name.Contains($key)) { $missing += $key }
    }
    if ($payload.service -ne "resume-platform" -or $missing.Count -gt 0) {
      return New-SmokeResult "Platform aggregate contract" $url $true "BAD_CONTRACT" $resp.StatusCode $elapsed ("Missing service keys: " + ($missing -join ", "))
    }
    return New-SmokeResult "Platform aggregate contract" $url $true "OK" $resp.StatusCode $elapsed "Service keys present"
  } catch {
    $elapsed = [int]((Get-Date) - $started).TotalMilliseconds
    return New-SmokeResult "Platform aggregate contract" $url $true "DOWN" $null $elapsed $_.Exception.Message
  }
}

$checks = @(
  @{ Name = "$($Platform.services.backend.name) health"; Url = $Platform.services.backend.healthUrl; Required = $true },
  @{ Name = "Platform aggregate health"; Url = "$($Platform.services.backend.url)/api/platform/health"; Required = $true },
  @{ Name = $Platform.services.landing.name; Url = $Platform.services.landing.url; Required = $false },
  @{ Name = $Platform.services.optimizer.name; Url = $Platform.services.optimizer.url; Required = $false },
  @{ Name = $Platform.services.generator.name; Url = $Platform.services.generator.url; Required = $false },
  @{ Name = "$($Platform.services.jobRadar.name) health"; Url = $Platform.services.jobRadar.healthUrl; Required = $false }
)

$results = foreach ($check in $checks) {
  Test-HttpEndpoint -Name $check.Name -Url $check.Url -Required ([bool]$check.Required)
}

$results += Test-PlatformAggregateContract
$results += Test-LandingLinks
$results += Test-RequestIdContract "Backend request id contract" $Platform.services.backend.healthUrl $true $false
$results += Test-RequestIdContract "Platform request id contract" "$($Platform.services.backend.url)/api/platform/health" $true $false
$results += Test-RequestIdContract "Generator API request id contract" "$($Platform.services.generator.url)/api/ai-status" $false $true
$results += Test-RequestIdContract "JobRadar request id contract" $Platform.services.jobRadar.healthUrl $false $false
$results += Test-JobRadarUiContract
$results += Test-GeneratorFlowContract

$results | Format-Table -AutoSize

$failedRequired = @($results | Where-Object { $_.Required -and $_.Status -ne "OK" })
$failedOptional = @($results | Where-Object { -not $_.Required -and $_.Status -ne "OK" })
$failedContracts = @($results | Where-Object { $_.Status -eq "BAD_CONTRACT" })

if ($failedContracts.Count -gt 0) {
  if ($AllowOffline) {
    Write-Host "Runtime contract checks failed, but -AllowOffline was set. Treating smoke as advisory." -ForegroundColor Yellow
    exit 0
  }
  Write-Host "Smoke failed: one or more online services violate runtime contracts." -ForegroundColor Red
  exit 1
}

if ($failedRequired.Count -gt 0) {
  if ($AllowOffline) {
    Write-Host "Required service or contract checks failed, but -AllowOffline was set. Treating smoke as advisory." -ForegroundColor Yellow
    exit 0
  }
  Write-Host "Smoke failed: required services or platform contracts are not healthy. Start the platform with .\start.ps1, then rerun npm run smoke." -ForegroundColor Red
  exit 1
}

if ($failedOptional.Count -gt 0) {
  Write-Host "Smoke warning: optional neighbor services are not all online." -ForegroundColor Yellow
}

Write-Host "Smoke checks completed." -ForegroundColor Green
exit 0
