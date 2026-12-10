# Profile C：裁判文书查询 API（Spring Boot）

薄查询层：白名单 `queryKey` → Spark SQL 查 `judgment.judgment_main` → JSON。  
本机演示用 **docker exec → spark-sql**（避开 Hive JDBC 与宿主 JDK 17 的 `tools.jar` 冲突）；生产可换成 Hive JDBC / Thrift 或常驻 Spark Session。

## 依赖

1. **Profile A 已启动**（含 `spark-master`），且已跑过 ETL，存在表 `judgment.judgment_main`
2. 宿主已装 **JDK 17+**、**Maven 3.8+**、**Docker CLI**（与 Desktop 同机）

## 代码位置

| 路径 | 说明 |
|------|------|
| [`apps/judgment-query-api`](../../apps/judgment-query-api) | Spring Boot 3.2 工程 |
| [`apps/query-ui`](../../apps/query-ui) | Vite + Vue 演示页（代理 `/api` → 8088） |
| 本 README | 启停与 curl 验收 |

## 启动

```powershell
# 1) Profile A
cd infra\profile-a
.\scripts\start.ps1

# 2) 构建并启动 API（默认端口 8088，避开 Spark UI 8080）
cd apps\judgment-query-api
mvn -DskipTests package
java -jar .\target\judgment-query-api-0.1.0-SNAPSHOT.jar
```

可选开发热启：`mvn spring-boot:run`

### 演示 UI（可选）

API 起来后另开窗口：

```powershell
cd apps\query-ui
npm install
npm run dev
```

浏览器打开 http://localhost:5173 ，选择 queryKey 点查询即可。

## 接口

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/api/health` | 探活 |
| GET | `/api/query/keys` | 允许的 queryKey |
| GET | `/api/query?queryKey=list` | 白名单查询 |
| POST | `/api/query` | Body：`{"queryKey":"by_year"}` |

**允许的 queryKey：** `list` | `by_year` | `by_court` | `by_reason`  
仅读 `judgment.judgment_main`；拒绝未知 key / DDL / 多语句。

## curl 示例（PowerShell 用 curl.exe）

```powershell
curl.exe -s http://localhost:8088/api/health
curl.exe -s http://localhost:8088/api/query/keys
curl.exe -s "http://localhost:8088/api/query?queryKey=list"
curl.exe -s "http://localhost:8088/api/query?queryKey=by_year"
curl.exe -s -X POST http://localhost:8088/api/query `
  -H "Content-Type: application/json" `
  --data-raw "{\"queryKey\":\"by_court\"}"
```

首次查询会拉起容器内 spark-sql，冷启动可能需数十秒。API 侧需边读 stdout 边等待进程结束，避免管道堵死导致误报超时（见 `SparkSqlBridge`）。

## 配置

见 `apps/judgment-query-api/src/main/resources/application.yml`：

- `server.port`：默认 `8088`
- `app.spark.container`：默认 `spark-master`
- `app.spark.timeout-seconds`：默认 `120`

## 与 A/B 的关系

```text
Profile A（批 ETL / judgment_main）──► Profile C（本 API）
Profile B（Kafka 流，可选演示）──► 写 HDFS stream 路径（本 API 默认不查 stream）
```

## 已知限制（演示向）

- 查询桥为 `docker exec spark-sql`，非生产连接池/Thrift。  
- 请避免同时开交互式 `spark-sql` 与 UI 查询，以免 Worker 内存打满。  
- Redis 缓存、ES、LLM 等不在本 Profile 范围。
