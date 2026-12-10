# Profile B start: Kafka only (requires Profile A network "hadoop")
# Usage: .\scripts\start.ps1
param(
  [switch]$Pull
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

$net = docker network ls --format "{{.Name}}" | Where-Object { $_ -eq "hadoop" }
if (-not $net) {
  throw "Docker network 'hadoop' not found. Start Profile A first: ..\profile-a\scripts\start.ps1"
}

if ($Pull) {
  docker compose -f docker-compose.yml pull
}

Write-Host "==> docker compose up -d (Kafka)"
docker compose -f docker-compose.yml up -d
if ($LASTEXITCODE -ne 0) { throw "compose up failed" }

Write-Host "==> wait for Kafka (~15s)..."
Start-Sleep -Seconds 15

Write-Host ""
Write-Host "Started Profile B (Kafka)."
Write-Host "  Next: .\scripts\produce-sample.ps1"
Write-Host "        .\scripts\run-stream.ps1"
Write-Host "  Stop: .\scripts\stop.ps1"
