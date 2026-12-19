# Run every experiment in order, unattended. A failed step is logged and the next step still runs.
#   powershell -ExecutionPolicy Bypass -File scripts\run_all.ps1 [-Jobs 9] [-Out results]
# Log: <Out>\run_all.log. The scale step needs data_scale\ (python scripts\build_scale_pools.py).
param([int]$Jobs = 9, [string]$Out = "results")
$ErrorActionPreference = "Continue"
Set-Location (Split-Path $PSScriptRoot -Parent)
if (-not $env:KGDIET_BACKEND) { $env:KGDIET_BACKEND = "memory" }
$env:PYTHONPATH = "src"
New-Item -ItemType Directory -Force $Out | Out-Null
$log = Join-Path $Out "run_all.log"

foreach ($part in "ladder", "solvers", "sensitivity", "scale", "pareto") {
    "[{0}] START {1}" -f (Get-Date -Format "HH:mm:ss"), $part | Tee-Object -FilePath $log -Append
    poetry run python scripts\run_all.py $part --results $Out --jobs $Jobs 2>&1 | Tee-Object -FilePath $log -Append
    "[{0}] END   {1} (exit {2})" -f (Get-Date -Format "HH:mm:ss"), $part, $LASTEXITCODE | Tee-Object -FilePath $log -Append
}
"[{0}] ALL DONE" -f (Get-Date -Format "HH:mm:ss") | Tee-Object -FilePath $log -Append
