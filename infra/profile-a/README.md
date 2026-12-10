# Profile A：16G 瘦身 Compose 启停说明

单机 Docker 上的**伪分布式**（1 个 NameNode / 1 个 DataNode / 1 个 Spark Worker）。  
镜像基于 [Big Data Europe](https://github.com/big-data-europe)（`bde2020/*`），参考 [docker-hadoop-workbench](https://github.com/bambrow/docker-hadoop-workbench) 裁切，适配 **约 16G 内存** 的宿主机，数据卷使用本机 bind mount（默认路径见 `scripts/init-dirs.ps1`）。

## 目录

| 路径 | 用途 |
|------|------|
| `infra/profile-a/docker-compose.yml` | 默认 7 容器；`--profile yarn` 再加 RM+NM |
| `infra/profile-a/hadoop.env` | HDFS/Hive/YARN 参数（YARN 已压到 4G 级） |
| `infra/profile-a/conf/spark-defaults.conf` | driver 1g / executor 2g（禁止上游 16g） |
| `infra/profile-a/conf/spark-hive-site.xml` | Spark 连 `thrift://hive-metastore:9083` |
| `infra/profile-a/scripts/*.ps1` | 建目录 / 启停 / 验收 / 跑 ETL |
| `infra/profile-a/jobs/` | 可重复 Spark SQL：judgment ETL + 统计 |
| 本机数据目录（脚本创建） | namenode / datanode / hive-metastore 数据 |

## 默认起哪些服务（7 个）

| 容器 | 端口 | 内存上限（compose） |
|------|------|---------------------|
| namenode | 9870, 9000 | 1g |
| datanode | 9864 | 1g |
| hive-metastore-postgresql | （内网 5432） | 512m |
| hive-metastore | 9083 | 1g |
| hive-server | 10000, 10002 | 1g |
| spark-master | 8080, **17077→7077**, 4040 | 1.5g |
| spark-worker | 8081 | 3.5g |

**刻意去掉**：Presto、YARN History、Spark History、默认不启 YARN。  
粗估常驻约 **8～10GB+**（另留系统/浏览器）；适合样例与约数万行级批处理演示。

可选 YARN（Hive 跑 `count` 等默认走 MR 的任务时）：

```powershell
.\scripts\start.ps1 -WithYarn
```

会多起 `resourcemanager:8088`、`nodemanager:8042`（再占约 3G，慎用）。

## 前置条件

1. Docker Desktop 已启动（`docker version` 能看到 Server）。
2. 若使用 Windows 盘符 bind mount：Docker **File sharing** 需包含该盘符。
3. 内存建议给 Docker **至少 10GB**（Desktop → Resources）。
4. 若脚本被策略拦截，当前窗口执行一次：

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

## 启动

在 PowerShell 中：

```powershell
cd infra\profile-a
.\scripts\start.ps1
```

首次拉镜像较慢，可加 `-Pull`：

```powershell
.\scripts\start.ps1 -Pull
```

`start.ps1` 会：创建数据目录 → `up -d` → 等待约 20s → 把 `conf/spark-*` 拷进 `spark-master`。

等价手工命令：

```powershell
.\scripts\init-dirs.ps1
docker compose -f docker-compose.yml up -d
# 等容器 healthy / 约 20s 后再执行：
docker cp .\conf\spark-hive-site.xml spark-master:/spark/conf/hive-site.xml
docker cp .\conf\spark-defaults.conf spark-master:/spark/conf/spark-defaults.conf
```

## 停止

```powershell
cd infra\profile-a
.\scripts\stop.ps1
```

- 默认：停容器，**保留**本机数据目录。  
- `.\scripts\stop.ps1 -Wipe`：`down -v`（本 compose 几乎无 named volume；本机目录仍在，要清空请手动删文件夹）。

测完记得停，省内存。

## 验收

一键：

```powershell
.\scripts\verify.ps1
```

或手工：

```powershell
# 1) HDFS
docker exec -it namenode hdfs dfs -ls /

# 2) Hive
docker exec -it hive-server bash -c "hive -e 'show databases;'"

# 3) Spark SQL（能看到与 Hive 相同的库即通）
docker exec -it spark-master spark/bin/spark-sql -e "show databases;"
```

Web：

- NameNode：http://localhost:9870  
- Spark Master：http://localhost:8080  
- Spark Master RPC（宿主机）：`localhost:17077` → 容器 `7077`（Windows 常把 7077 划进保留端口段）  
- HiveServer2 UI：http://localhost:10002  

## 下游：查询 API（Profile C）

批表就绪后可起 Spring Boot 白名单查询：见 [`../profile-c/README.md`](../profile-c/README.md)（`apps/judgment-query-api`，端口 **8088**）。

## 上传样例（判决 JSON）

样例建议为 **JSON Lines**（一行一案）：

```powershell
docker exec -it namenode hdfs dfs -mkdir -p /data/judgment/raw
docker cp "path\to\judgment_sample.jsonl" namenode:/tmp/judgment_sample.jsonl
docker exec -it namenode hdfs dfs -put -f /tmp/judgment_sample.jsonl /data/judgment/raw/
docker exec -it namenode hdfs dfs -ls /data/judgment/raw
```

聚合统计优先用 **Spark SQL**，避免默认无 YARN 时 Hive MR 卡住。

## Parquet ETL + 统计 SQL

### 数据分层（设计说明）

| 层 | HDFS 路径 | 说明 |
|----|-----------|------|
| raw | `/data/judgment/raw/*.jsonl` | 原始嵌套 JSON |
| 主表文件 | `/data/judgment/parquet/year=YYYY/` | 展平后的 Parquet；`year` 为分区目录 |
| 元数据 | Hive Metastore 表 `judgment.judgment_main` | 表名 → LOCATION，不是「数据存在 Hive 里」 |

冻结字段：`id, title, caseType, judgementType, judgementDate, publishDate, court_name, reason_name, keywords, judges`（+ 分区键 `year` / `month`）。

**一键（推荐）**——栈已 `start`，且 raw 已在 HDFS：

```powershell
cd infra\profile-a
.\scripts\run-judgment-etl.ps1          # ETL + 统计
.\scripts\run-judgment-etl.ps1 -StatsOnly   # 仅统计
```

脚本会把 [`jobs/judgment_etl.sql`](jobs/judgment_etl.sql) / [`jobs/judgment_stats.sql`](jobs/judgment_stats.sql) 拷进 `spark-master` 再 `spark-sql -f` 执行。

**手工验收：**

```powershell
docker exec namenode hdfs dfs -ls -R /data/judgment/parquet
# 应看到 year=.../ 与 part-*.parquet

docker exec -it spark-master spark/bin/spark-sql
```

```sql
SELECT count(*) FROM judgment.judgment_main;
SELECT year, count(*) AS num FROM judgment.judgment_main GROUP BY year;
SELECT court_name, count(*) AS num FROM judgment.judgment_main GROUP BY court_name;
SELECT reason_name, count(*) AS num FROM judgment.judgment_main GROUP BY reason_name;
```

注意：

1. 表在库 **`judgment`**，请写 `judgment.judgment_main` 或先 `USE judgment`（新开 spark-sql 默认在 `default`）。
2. **同时只开一个** spark-sql：Worker 约 3GiB，旧会话常占 2GiB，新查询会 `WAITING` / `has not accepted any resources`。用完 `quit;`；或 `docker compose restart spark-worker`。
3. Spark SQL **不支持** `INSERT OVERWRITE DIRECTORY ... PARTITIONED BY`；本仓库用「建分区表 + `INSERT OVERWRITE TABLE`」。
4. 本镜像 spark-sql 控制台经常**不打印表头**；用 `DESCRIBE judgment.judgment_main` 看列名即可。

复现：`.\scripts\stop.ps1` → `.\scripts\start.ps1` →（raw 还在则跳过 put）→ `.\scripts\run-judgment-etl.ps1`。

## 与上游 demo 的差异（设计说明）

| 项 | 上游 workbench | 本 Profile A |
|----|----------------|--------------|
| 部署 | 单机多容器伪分布式 | 同左 |
| 服务数 | 11～12（含 Presto/YARN 等） | 默认 7 |
| 数据盘 | Docker named volume | 本机 bind mount |
| Spark 内存 | driver/executor 16g | **1g / 2g** |
| YARN NM | 宣称 16GB | 可选且 **4GB** |
| Hive JDBC URL | 曾写错 metastore 主机名 | 已指向 `hive-metastore-postgresql` |

## 常见问题

1. **mount denied / 盘符无法访问**  
   Docker Desktop 把数据盘加入 File sharing，应用并重启 Docker。

2. **namenode 起不来 / 格式化提示**  
   首次空目录正常；若换过 `CLUSTER_NAME` 或元数据损坏，清空本机 namenode 数据目录后重建（会丢 HDFS 数据）。

3. **Spark：Initial job has not accepted any resources**  
   先看 http://localhost:8080：是否有旧 `SparkSQL` 占满 2GiB。全部 `quit;` 或 `docker compose restart spark-worker`；并确认已 `docker cp` 过 `spark-defaults`。

4. **Hive `count(*)` 失败 / 等 YARN**  
   默认无 YARN。改用 Spark SQL，或 `.\scripts\start.ps1 -WithYarn`。

5. **内存打满**  
   先 `.\scripts\stop.ps1`；不要同时开大 IDE + 全量栈；禁止改回 16g Spark。

6. **`hdfs dfs -ls` 报 No such file**  
   核对路径是 `/data/judgment/parquet`。

7. **`Table or view not found: judgment_main`**  
   使用 `judgment.judgment_main` 或 `USE judgment`。

## 相关模块

- Profile B：[`../profile-b/README.md`](../profile-b/README.md)（Kafka + Structured Streaming，测完可停）  
- Profile C：[`../profile-c/README.md`](../profile-c/README.md)（Spring Boot 白名单查询 API）

---

**自检**：`stop` → `start` → `run-judgment-etl.ps1` 后，HDFS 上有分区目录且 `judgment.judgment_main` 可查 → 批 ETL 检查点通过。
