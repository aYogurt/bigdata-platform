# Profile B stop: remove Kafka container (HDFS/Spark in Profile A untouched)
param(
  [switch]$Wipe
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

if ($Wipe) {
  Write-Host "==> docker compose down -v"
  docker compose -f docker-compose.yml down -v
} else {
  Write-Host "==> docker compose down"
  docker compose -f docker-compose.yml down
}

Write-Host "Stopped Profile B. Profile A (if running) is unchanged."
