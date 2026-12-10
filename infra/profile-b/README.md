# Profile B：Kafka → Spark Structured Streaming → HDFS（薄演示）

单机约 **16G** 下按需开启；与 Profile A **同网** `hadoop`，测完请停 B 省内存。

## 依赖

1. Profile A 已启动（NameNode / Spark）  
2. Docker 网络名 `hadoop` 已存在  

## 目录

| 路径 | 用途 |
|------|------|
| `docker-compose.yml` | 仅 Bitnami Kafka 3.6（KRaft，无 ZK），`mem_limit` 768m |
| `scripts/start.ps1` / `stop.ps1` | 启停 Kafka |
| `scripts/produce-sample.ps1` | 创建 topic + 灌 3 条精简 JSON |
| `scripts/run-stream.ps1` | `spark-submit` + kafka 包，写 HDFS 约 90s |
| `jobs/stream_judgment.py` | Structured Streaming 作业 |

## 一键演示（约 15～20 分钟，首次拉镜像更久）

```powershell
# 若 A 未起
cd infra\profile-a
.\scripts\start.ps1

# 起 Kafka 并跑流
cd infra\profile-b
.\scripts\start.ps1          # 首次可加 -Pull
.\scripts\produce-sample.ps1
.\scripts\run-stream.ps1     # 首次会下载 spark-sql-kafka 依赖

# 验收
docker exec namenode hdfs dfs -ls -R /data/judgment/stream/out

# 测完停 Kafka（保留 A）
.\scripts\stop.ps1
```

## 数据说明

- Topic：`judgment_events`  
- 消息：少量演示用短 JSON  
- 输出：`hdfs://namenode:9000/data/judgment/stream/out`  
- Checkpoint：`.../stream/checkpoint`（重跑若乱可删该目录后再跑）

## 设计说明

- 离线：Profile A 批 ETL（Parquet）  
- 准实时：Profile B Kafka + Structured Streaming 落地 HDFS  
- 资源策略：模块化 Compose，流式测完即停  

## 常见问题

1. **network hadoop not found** → 先起 Profile A  
2. **spark-submit 下包很慢/失败** → 检查 Docker 联网；可重试 `run-stream.ps1`  
3. **out 目录为空** → 先 `produce-sample.ps1` 再跑 stream；或检查 8080 Worker 是否 Alive  
4. **内存紧张** → `.\scripts\stop.ps1`，不要同时开 YARN  
