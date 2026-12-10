# Profile A 启动：HDFS + Hive + Spark（默认不含 YARN）
# 用法：
#   .\scripts\start.ps1
#   .\scripts\start.ps1 -WithYarn
#   .\scripts\start.ps1 -Pull
param(
  [switch]$WithYarn,
  [switch]$Pull
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

& "$PSScriptRoot\init-dirs.ps1"

$composeArgs = @("-f", "docker-compose.yml")
if ($WithYarn) {
  $composeArgs = @("--profile", "yarn") + $composeArgs
}

if ($Pull) {
  docker compose @composeArgs pull
}

Write-Host "==> docker compose up -d"
docker compose @composeArgs up -d
if ($LASTEXITCODE -ne 0) { throw "compose up failed" }

Write-Host "==> wait for namenode / metastore (约 20s)..."
Start-Sleep -Seconds 20

Write-Host "==> inject Spark conf (hive-site + spark-defaults)"
docker cp "$Root\conf\spark-hive-site.xml" spark-master:/spark/conf/hive-site.xml
docker cp "$Root\conf\spark-defaults.conf" spark-master:/spark/conf/spark-defaults.conf

Write-Host ""
Write-Host "Started. Quick checks:"
Write-Host "  docker compose -f docker-compose.yml ps"
Write-Host "  .\scripts\verify.ps1"
Write-Host "  http://localhost:9870  (NameNode)"
Write-Host "  http://localhost:8080  (Spark Master)"
Write-Host ""
if (-not $WithYarn) {
  Write-Host "YARN not started. Hive 聚合 SQL 如失败，可: .\scripts\start.ps1 -WithYarn"
}
