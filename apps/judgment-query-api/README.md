# judgment-query-api

Spring Boot 3.2 薄查询 API（Profile C）。说明与 curl 见 [`infra/profile-c/README.md`](../../infra/profile-c/README.md)。

```powershell
mvn -DskipTests package
java -jar .\target\judgment-query-api-0.1.0-SNAPSHOT.jar
```

Requires Profile A (`spark-master`) + table `judgment.judgment_main`.
