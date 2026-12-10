# 创建 E 盘数据目录（首次或换机后执行一次）
$ErrorActionPreference = "Stop"
$roots = @(
  "E:\Docker\hadoop-profile-a\namenode",
  "E:\Docker\hadoop-profile-a\datanode",
  "E:\Docker\hadoop-profile-a\hive-metastore"
)
foreach ($p in $roots) {
  New-Item -ItemType Directory -Force -Path $p | Out-Null
  Write-Host "OK $p"
}
Write-Host "Done. Ensure Docker Desktop has access to E: drive (Settings -> Resources -> File sharing)."
