# =============================================================================
# 注释版（仅供阅读理解；真正执行请用同目录的 run-judgment-etl.ps1）
# 文件名：run-judgment-etl.annotated.ps1
# =============================================================================
#
# 【这是什么语言？】
#   - 扩展名 .ps1 = Windows PowerShell 脚本（不是 Linux 的 bash/shell）。
#   - 在 PowerShell 里运行：.\scripts\run-judgment-etl.ps1
#
# 【里面有没有 shell 命令？】
#   - 严格说：这里写的是「PowerShell 语句」+ 调用外部程序「docker」。
#   - docker cp / docker exec / docker ps 是 Docker 客户端命令（跨平台 CLI），
#     在 cmd、PowerShell、bash 里都能敲，看起来像「命令行」，但不是 bash 脚本。
#   - 真正进容器后执行的 spark-sql、hdfs，才是 Linux 容器里的程序。
#
# 【整体在干什么？（三步）】
#   1) 检查 spark-master、namenode 容器是否在跑
#   2) 把 jobs/*.sql 拷进容器 → spark-sql -f 跑 ETL（可选跳过）
#   3) 再跑统计 SQL；中间用 hdfs dfs -ls 看一眼 Parquet 目录
#
# 【用法】
#   .\scripts\run-judgment-etl.ps1              # ETL + 统计
#   .\scripts\run-judgment-etl.ps1 -StatsOnly   # 只跑统计（表已存在时）
# =============================================================================

# ----- 参数：开关型参数，带了 -StatsOnly 就是 $true，否则 $false -----
param(
  [switch]$StatsOnly
)

# 出错立即停（不要吞掉错误继续跑）
$ErrorActionPreference = "Stop"

# $PSScriptRoot = 本脚本所在目录，即 ...\infra\profile-a\scripts
# Split-Path -Parent = 上一级，即 ...\infra\profile-a（仓库里 Profile A 的根）
$Root = Split-Path -Parent $PSScriptRoot

# 后续相对路径都相对于 profile-a 根目录
Set-Location $Root

# 拼出两个 SQL 文件的完整 Windows 路径
$etlSql = Join-Path $Root "jobs\judgment_etl.sql"
$statsSql = Join-Path $Root "jobs\judgment_stats.sql"

# ----- 小函数：用 docker ps 查容器是否在跑 -----
# docker ps -q        只输出容器 ID（安静模式）
# -f "name=$Name"     按名字过滤（如 spark-master）
# 若没有 ID → 容器没起，抛错提示先 start.ps1
function Assert-ContainerRunning([string]$Name) {
  $id = docker ps -q -f "name=$Name"
  if (-not $id) {
    throw "Container '$Name' is not running. Start stack: .\scripts\start.ps1"
  }
}

# 跑作业前必须有这两个容器：Spark 跑 SQL，NameNode 上有 HDFS
Assert-ContainerRunning "spark-master"
Assert-ContainerRunning "namenode"

# ----- 默认跑 ETL；若加了 -StatsOnly 则跳过整块 -----
if (-not $StatsOnly) {
  # 本地 SQL 文件必须存在
  if (-not (Test-Path $etlSql)) { throw "Missing $etlSql" }

  Write-Host "==> ETL: copy + spark-sql -f judgment_etl.sql"

  # 【Docker 命令】把宿主机上的 .sql 拷进容器内 /tmp/
  # 语法：docker cp <本地文件> <容器名>:<容器内路径>
  docker cp $etlSql "spark-master:/tmp/judgment_etl.sql"
  if ($LASTEXITCODE -ne 0) { throw "docker cp etl failed" }

  # 【Docker 命令】在已运行的容器里执行命令
  # spark/bin/spark-sql -f = 非交互：读文件里的 SQL 依次执行（建库/视图/表/INSERT）
  # 注意：这是容器 Linux 路径 /tmp/...，不是 Windows 的 E:\...
  docker exec spark-master spark/bin/spark-sql -f /tmp/judgment_etl.sql
  if ($LASTEXITCODE -ne 0) { throw "judgment_etl.sql failed" }

  Write-Host "==> HDFS parquet layout"

  # 在 namenode 容器里列 HDFS 目录（看 year=2014/ 等分区是否写出）
  # hdfs dfs -ls -R = Hadoop 的「递归列目录」，类似 Linux ls -R，但是对 HDFS
  docker exec namenode hdfs dfs -ls -R /data/judgment/parquet
}

# ----- 统计 SQL：默认和 ETL 都会跑；-StatsOnly 时只跑这里 -----
if (-not (Test-Path $statsSql)) { throw "Missing $statsSql" }

Write-Host "==> Stats: copy + spark-sql -f judgment_stats.sql"
docker cp $statsSql "spark-master:/tmp/judgment_stats.sql"
if ($LASTEXITCODE -ne 0) { throw "docker cp stats failed" }

docker exec spark-master spark/bin/spark-sql -f /tmp/judgment_stats.sql
if ($LASTEXITCODE -ne 0) { throw "judgment_stats.sql failed" }

Write-Host ""
Write-Host "Done. Tip: quit other spark-sql sessions so Worker memory is free."
Write-Host "  Query: SELECT * FROM judgment.judgment_main;"

# =============================================================================
# 和「手工操作」的对应关系
#
#   你以前手工：
#     docker exec -it spark-master spark/bin/spark-sql
#     然后一行行粘贴 SQL
#
#   这个脚本：
#     docker cp  SQL文件 → 容器
#     docker exec spark-sql -f 文件   （-f = 从文件读，不必 -it 交互）
#
# 数据流（逻辑在 judgment_etl.sql 里，不在本 ps1 里）：
#   HDFS raw JSONL → Spark 展平 → Parquet 分区目录 + 表 judgment.judgment_main
# =============================================================================
