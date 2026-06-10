$RootDir = $args[0]
. "$RootDir\scripts\platform-config.ps1"
$Platform = Get-PlatformConfig -RootDir $RootDir
$VenvDir = Join-Path $RootDir "backend\.venv"
Set-Location (Join-Path $RootDir "apps\job-radar")
$Host.UI.RawUI.WindowTitle = "Job Radar ($($Platform.services.jobRadar.port))"
& (Join-Path $VenvDir "Scripts\python") boss_app.py --host $Platform.services.jobRadar.host --port $Platform.services.jobRadar.port
