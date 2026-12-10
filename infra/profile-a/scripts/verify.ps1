# Profile A 三条验收（HDFS / Hive / Spark）
# 用法：集群已 start 后执行  .\scripts\verify.ps1
$ErrorActionPreference = "Continue"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

Write-Host "==> 1) HDFS ls /"
docker exec namenode hdfs dfs -ls /
if ($LASTEXITCODE -ne 0) { Write-Host "[FAIL] HDFS" -ForegroundColor Red } else { Write-Host "[OK] HDFS" -ForegroundColor Green }

Write-Host ""
Write-Host "==> 2) Hive show databases"
docker exec hive-server bash -c "hive -e 'show databases;'"
if ($LASTEXITCODE -ne 0) { Write-Host "[FAIL] Hive" -ForegroundColor Red } else { Write-Host "[OK] Hive" -ForegroundColor Green }

Write-Host ""
Write-Host "==> 3) Spark SQL show databases"
docker exec spark-master spark/bin/spark-sql -e "show databases;"
if ($LASTEXITCODE -ne 0) { Write-Host "[FAIL] Spark SQL" -ForegroundColor Red } else { Write-Host "[OK] Spark SQL" -ForegroundColor Green }

Write-Host ""
Write-Host "Web: NameNode http://localhost:9870 | Spark http://localhost:8080 | Hive UI http://localhost:10002"
