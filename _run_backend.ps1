$RootDir = $args[0]
. "$RootDir\scripts\platform-config.ps1"
$Platform = Get-PlatformConfig -RootDir $RootDir
$VenvDir = Join-Path $RootDir "backend\.venv"
$env:PYTHONPATH = Join-Path $RootDir "backend"
$env:FORCE_SQLITE = "1"
if ($env:APP_ENV -ne "production") {
  $env:DATABASE_URL = ""
  $env:SUPABASE_DATABASE_URL = ""
  $env:POSTGRES_URL = ""
}
Set-Location (Join-Path $RootDir "backend")
$Host.UI.RawUI.WindowTitle = "Resume Platform - Backend ($($Platform.services.backend.port))"
& (Join-Path $VenvDir "Scripts\python") -m uvicorn app.main:app --host $Platform.services.backend.host --port $Platform.services.backend.port --reload
