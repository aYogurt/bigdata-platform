# Run judgment Spark SQL jobs (ETL / stats)
# Usage:
#   .\scripts\run-judgment-etl.ps1
#   .\scripts\run-judgment-etl.ps1 -StatsOnly
param(
  [switch]$StatsOnly
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

$etlSql = Join-Path $Root "jobs\judgment_etl.sql"
$statsSql = Join-Path $Root "jobs\judgment_stats.sql"

function Assert-ContainerRunning([string]$Name) {
  $id = docker ps -q -f "name=$Name"
  if (-not $id) {
    throw "Container '$Name' is not running. Start stack: .\scripts\start.ps1"
  }
}

Assert-ContainerRunning "spark-master"
Assert-ContainerRunning "namenode"

if (-not $StatsOnly) {
  if (-not (Test-Path $etlSql)) { throw "Missing $etlSql" }
  Write-Host "==> ETL: copy + spark-sql -f judgment_etl.sql"
  docker cp $etlSql "spark-master:/tmp/judgment_etl.sql"
  if ($LASTEXITCODE -ne 0) { throw "docker cp etl failed" }
  docker exec spark-master spark/bin/spark-sql -f /tmp/judgment_etl.sql
  if ($LASTEXITCODE -ne 0) { throw "judgment_etl.sql failed" }
  Write-Host "==> HDFS parquet layout"
  docker exec namenode hdfs dfs -ls -R /data/judgment/parquet
}

if (-not (Test-Path $statsSql)) { throw "Missing $statsSql" }
Write-Host "==> Stats: copy + spark-sql -f judgment_stats.sql"
docker cp $statsSql "spark-master:/tmp/judgment_stats.sql"
if ($LASTEXITCODE -ne 0) { throw "docker cp stats failed" }
docker exec spark-master spark/bin/spark-sql -f /tmp/judgment_stats.sql
if ($LASTEXITCODE -ne 0) { throw "judgment_stats.sql failed" }

Write-Host ""
Write-Host "Done. Tip: quit other spark-sql sessions so Worker memory is free."
Write-Host "  Query: SELECT * FROM judgment.judgment_main;"
