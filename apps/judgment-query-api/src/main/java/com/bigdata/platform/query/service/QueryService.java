package com.bigdata.platform.query.service;

import com.bigdata.platform.query.spark.SparkSqlBridge;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import org.springframework.stereotype.Service;

@Service
public class QueryService {

  private final QueryCatalog catalog;
  private final SparkSqlBridge spark;

  public QueryService(QueryCatalog catalog, SparkSqlBridge spark) {
    this.catalog = catalog;
    this.spark = spark;
  }

  public Map<String, Object> run(String queryKey) {
    QueryCatalog.CatalogEntry entry = catalog.resolve(queryKey);
    List<Map<String, Object>> rows = spark.query(entry.sql(), entry.columns());
    Map<String, Object> body = new LinkedHashMap<>();
    body.put("queryKey", queryKey.trim().toLowerCase(Locale.ROOT));
    body.put("sql", entry.sql());
    body.put("rowCount", rows.size());
    body.put("rows", rows);
    return body;
  }

  public Map<String, Object> listKeys() {
    Map<String, Object> body = new LinkedHashMap<>();
    body.put("allowedQueryKeys", catalog.keys());
    body.put(
        "note",
        "POST /api/query {\"queryKey\":\"list|by_year|by_court|by_reason\"}. "
            + "Requires Profile A (spark-master) and table judgment.judgment_main. "
            + "Bridge: docker exec spark-sql (demo); production can swap Hive JDBC/Thrift.");
    return body;
  }
}
