# Run Kafka -> HDFS Structured Streaming demo (~90s)
# Prerequisite: Profile A (Spark+HDFS) + Profile B (Kafka) + produce-sample.ps1
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

$job = Join-Path $Root "jobs\stream_judgment.py"

foreach ($n in @("spark-master", "namenode", "kafka")) {
  if (-not (docker ps -q -f "name=$n")) {
    throw "Container '$n' is not running."
  }
}

Write-Host "==> mkdir HDFS stream paths"
docker exec namenode hdfs dfs -mkdir -p /data/judgment/stream/out
docker exec namenode hdfs dfs -mkdir -p /data/judgment/stream/checkpoint

Write-Host "==> copy job + spark-submit (downloads kafka package on first run)"
docker cp $job "spark-master:/tmp/stream_judgment.py"
if ($LASTEXITCODE -ne 0) { throw "docker cp failed" }

# Spark 3.1.1 + Scala 2.12 kafka source
docker exec spark-master spark/bin/spark-submit `
  --master spark://spark-master:7077 `
  --deploy-mode client `
  --packages org.apache.spark:spark-sql-kafka-0-10_2.12:3.1.1 `
  --driver-memory 1g `
  --executor-memory 1g `
  --executor-cores 1 `
  /tmp/stream_judgment.py

if ($LASTEXITCODE -ne 0) { throw "spark-submit failed" }

Write-Host "==> HDFS stream output"
docker exec namenode hdfs dfs -ls -R /data/judgment/stream/out

Write-Host ""
Write-Host "Done. Peek: docker exec namenode hdfs dfs -cat /data/judgment/stream/out/*/*.json"
Write-Host "Stop Kafka when finished: .\scripts\stop.ps1"
