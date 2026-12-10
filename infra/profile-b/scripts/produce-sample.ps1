# Produce 3 tiny JSON messages into Kafka topic judgment_events
# Prerequisite: Profile A + Profile B started
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

$kid = docker ps -q -f "name=kafka"
if (-not $kid) { throw "kafka is not running. .\scripts\start.ps1 first." }

Write-Host "==> ensure topic judgment_events"
docker exec kafka bash -c "/opt/bitnami/kafka/bin/kafka-topics.sh --bootstrap-server localhost:9092 --create --if-not-exists --topic judgment_events --partitions 1 --replication-factor 1"
if ($LASTEXITCODE -ne 0) { throw "create topic failed" }

$lines = @(
  '{"id":"stream-1","caseType":"刑事","reason_name":"故意伤害罪","court_name":"演示中级人民法院"}',
  '{"id":"stream-2","caseType":"刑事","reason_name":"盗窃罪","court_name":"演示基层人民法院"}',
  '{"id":"stream-3","caseType":"刑事","reason_name":"故意杀人罪","court_name":"最高人民法院"}'
)

$payload = ($lines -join "`n") + "`n"
Write-Host "==> produce $($lines.Count) messages"
$payload | docker exec -i kafka bash -c "/opt/bitnami/kafka/bin/kafka-console-producer.sh --bootstrap-server localhost:9092 --topic judgment_events"
if ($LASTEXITCODE -ne 0) { throw "produce failed" }

Write-Host "Done. Next: .\scripts\run-stream.ps1"
