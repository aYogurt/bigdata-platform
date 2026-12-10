# bigdata-platform

单机 Docker 上的**伪分布式**大数据实验仓库：用裁判文书 JSON 样例跑通「存储 → 批处理 →（可选）流式 → 白名单查询 API」闭环。重点是 **Compose 分 Profile、资源裁剪与可复现脚本**，不是生产集群或业务报表系统。

面向约 **16GB** 内存的开发机；默认常驻约 8～10GB+（另留系统与浏览器）。

## 架构一览

```text
JSONL (raw)
    │
    ▼
 Profile A ── HDFS + Hive Metastore + Spark
    │            Spark SQL ETL → Parquet（year/month 分区）
    │            表：judgment.judgment_main
    │
    ├──────────► Profile C ── Spring Boot 白名单查询 API (+ 可选 Vue UI)
    │
    └──────────► Profile B ── Kafka → Structured Streaming → HDFS（按需启停）
```

| Profile | 内容 | 说明文档 |
|---------|------|----------|
| **A** | HDFS / Hive / Spark，批 ETL | [`infra/profile-a/README.md`](infra/profile-a/README.md) |
| **B** | Kafka + Spark Structured Streaming | [`infra/profile-b/README.md`](infra/profile-b/README.md) |
| **C** | `judgment-query-api` + `query-ui` | [`infra/profile-c/README.md`](infra/profile-c/README.md) |

## 仓库结构

```text
apps/
  judgment-query-api/   # Spring Boot 3.2，白名单 queryKey → Spark SQL → JSON
  query-ui/             # Vite + Vue 演示页
infra/
  profile-a/            # 批处理栈（Compose + 脚本 + Spark SQL 作业）
  profile-b/            # 流式薄演示（Kafka + PySpark Streaming）
  profile-c/            # 查询层说明（代码在 apps/）
tools/                  # 辅助脚本（如本地统计工具）
```

## 环境要求

- Docker Desktop（Windows 若使用盘符 bind mount，需在 File sharing 中放行该盘）
- 建议给 Docker **≥ 10GB** 内存
- 跑 Profile C：JDK 17+、Maven 3.8+
- 跑 UI：Node.js（`npm install` / `npm run dev`）
- 启停脚本为 PowerShell（`.ps1`）；等价操作也可用 `docker compose` / `docker exec`

## 快速开始（批 + 查询）

以下均在仓库根目录的相对路径下执行。

### 1. 启动 Profile A

```powershell
cd infra\profile-a
.\scripts\start.ps1
.\scripts\verify.ps1
```

首次可加 `-Pull` 拉镜像。详细端口与 FAQ 见 Profile A README。

### 2. 放入 raw 并跑 ETL

将 **JSON Lines** 样例放到 HDFS `/data/judgment/raw/`（步骤见 Profile A README），然后：

```powershell
cd infra\profile-a
.\scripts\run-judgment-etl.ps1
```

验收示例：

```powershell
docker exec -it spark-master spark/bin/spark-sql -e "SELECT count(*) FROM judgment.judgment_main;"
```

### 3. 启动查询 API（Profile C）

```powershell
cd apps\judgment-query-api
mvn -DskipTests package
java -jar .\target\judgment-query-api-0.1.0-SNAPSHOT.jar
```

```powershell
curl.exe -s http://localhost:8088/api/health
curl.exe -s "http://localhost:8088/api/query?queryKey=by_year"
```

可选 UI：

```powershell
cd apps\query-ui
npm install
npm run dev
```

浏览器打开 http://localhost:5173 。

### 4.（可选）流式 Profile B

需 A 已启动；测完请停 B 省内存。见 [`infra/profile-b/README.md`](infra/profile-b/README.md)。

## 查询 API 说明

- 仅允许固定 `queryKey`：`list` | `by_year` | `by_court` | `by_reason`（无任意 SQL）
- 演示实现：`docker exec` 进入 `spark-master` 执行 `spark-sql`；生产可替换为 JDBC / Thrift / 常驻 Session
- 首次查询有冷启动耗时；勿与交互式 `spark-sql` 同时抢 Worker 内存

## 常用 Web UI

| 服务 | URL |
|------|-----|
| NameNode | http://localhost:9870 |
| Spark Master | http://localhost:8080 |
| 查询 API | http://localhost:8088/api/health |
| 演示 UI | http://localhost:5173 |

宿主机 Spark RPC：`17077` → 容器 `7077`（避开 Windows 保留端口）。

## 设计取舍

- **分 Profile**：批常驻、流按需，避免 16G 机器同时拉满
- **Spark 内存**：driver 1g / executor 2g（刻意远低于上游 demo 的 16g）
- **数据分层**：HDFS raw JSONL → 分区 Parquet → Metastore 表名映射 LOCATION
- **查询安全**：HTTP 只暴露白名单 key，不开放任意 SQL

## 已知限制

- 单机伪分布式，**不是**多机 HA 生产集群
- 查询层为演示用进程桥，非连接池 / 高并发服务
- 样例与脱敏数据请自备；请勿将含个人信息的原始裁判文书提交到本仓库
- 当前启停脚本以 Windows PowerShell 为主

## 参考上游

- [Big Data Europe](https://github.com/big-data-europe)（`bde2020/*` 镜像）
- [docker-hadoop-workbench](https://github.com/bambrow/docker-hadoop-workbench)（裁切参考）

## License

本仓库为个人学习与演示用途。第三方镜像与依赖遵循其各自许可证。
