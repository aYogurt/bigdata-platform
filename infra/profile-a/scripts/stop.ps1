# Profile A 停止
# 用法：
#   .\scripts\stop.ps1           # 停容器，保留 E 盘数据
#   .\scripts\stop.ps1 -Wipe     # 停并删 compose 网络等；不删 E:\Docker\... 数据目录
param(
  [switch]$Wipe
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root

# 带上 yarn profile，确保可选容器一并停掉
$composeArgs = @("--profile", "yarn", "-f", "docker-compose.yml")

if ($Wipe) {
  Write-Host "==> docker compose down -v (named volumes; bind mounts on E: keep files)"
  docker compose @composeArgs down -v
} else {
  Write-Host "==> docker compose down"
  docker compose @composeArgs down
}

Write-Host "Stopped. Data on E:\Docker\hadoop-profile-a\ is kept unless you delete it manually."
