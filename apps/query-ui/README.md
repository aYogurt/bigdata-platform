# query-ui（演示页）

Vite + Vue 3 单页，调用 Profile C 的 `/api/query`。开发态通过代理访问 `localhost:8088`。

## 前置

1. Profile A 已起，表 `judgment.judgment_main` 存在  
2. `judgment-query-api` 已在 **8088** 运行  

```powershell
cd E:\Projects\bigdata-platform\apps\judgment-query-api
java -jar .\target\judgment-query-api-0.1.0-SNAPSHOT.jar
```

## 启动 UI

```powershell
cd E:\Projects\bigdata-platform\apps\query-ui
npm install
npm run dev
```

浏览器打开 http://localhost:5173  

选择 queryKey → 点「查询」。首次可能要等 20～40s（容器内 spark-sql 冷启动）。
