function Get-PlatformConfig {
  param([string]$RootDir)
  $ConfigPath = Join-Path $RootDir "config\platform.json"
  if (-not (Test-Path $ConfigPath)) {
    throw "Missing platform config: $ConfigPath"
  }
  return Get-Content -Raw $ConfigPath | ConvertFrom-Json
}
