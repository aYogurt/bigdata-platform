# jobs/ — 可重复的 Spark SQL 作业

| 文件 | 作用 |
|------|------|
| `judgment_etl.sql` | raw JSONL → 展平 → `judgment.judgment_main`（Parquet，`year`/`month` 分区） |
| `judgment_stats.sql` | 统计：按 year / court_name / reason_name |

一键 ETL（需栈已启动，且 HDFS 上已有 raw）：

```powershell
cd infra\profile-a
.\scripts\run-judgment-etl.ps1
.\scripts\run-judgment-etl.ps1 -StatsOnly
```

注意：

- 表在库 **`judgment`**，查询请用 `judgment.judgment_main`（或先 `USE judgment`）。
- **同时只开一个** `spark-sql` 会话（Worker 约 3GiB，旧会话占 2GiB 会导致新任务 WAITING）。
- `INSERT OVERWRITE DIRECTORY ... PARTITIONED BY` 在本镜像 Spark SQL **不支持**；本作业用「建分区表 + INSERT OVERWRITE TABLE」。
