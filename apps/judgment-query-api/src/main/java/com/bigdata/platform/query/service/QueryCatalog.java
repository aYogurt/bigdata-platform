package com.bigdata.platform.query.service;

import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import org.springframework.stereotype.Component;

/** Fixed query keys only — no free-form SQL from HTTP clients. */
@Component
public class QueryCatalog {

  public record CatalogEntry(String sql, List<String> columns) {}

  private static final String TABLE = "judgment.judgment_main";

  private static final Map<String, CatalogEntry> ENTRIES =
      Map.of(
          "list",
          new CatalogEntry(
              "SELECT id, title, caseType, judgementType, judgementDate, court_name, reason_name, year FROM "
                  + TABLE
                  + " LIMIT 100",
              List.of(
                  "id",
                  "title",
                  "caseType",
                  "judgementType",
                  "judgementDate",
                  "court_name",
                  "reason_name",
                  "year")),
          "by_year",
          new CatalogEntry(
              "SELECT year, COUNT(*) AS num FROM " + TABLE + " GROUP BY year",
              List.of("year", "num")),
          "by_court",
          new CatalogEntry(
              "SELECT court_name, COUNT(*) AS num FROM " + TABLE + " GROUP BY court_name",
              List.of("court_name", "num")),
          "by_reason",
          new CatalogEntry(
              "SELECT reason_name, COUNT(*) AS num FROM " + TABLE + " GROUP BY reason_name",
              List.of("reason_name", "num")));

  public Set<String> keys() {
    return ENTRIES.keySet();
  }

  public CatalogEntry resolve(String queryKey) {
    if (queryKey == null || queryKey.isBlank()) {
      throw new IllegalArgumentException("queryKey is required");
    }
    String key = queryKey.trim().toLowerCase(Locale.ROOT);
    CatalogEntry entry = ENTRIES.get(key);
    if (entry == null) {
      throw new IllegalArgumentException(
          "Unknown queryKey '" + queryKey + "'. Allowed: " + ENTRIES.keySet());
    }
    assertSafe(entry.sql());
    return entry;
  }

  static void assertSafe(String sql) {
    String s = sql.toLowerCase(Locale.ROOT);
    if (s.contains(";") || s.contains("--") || s.contains("/*")) {
      throw new IllegalArgumentException("SQL must be a single statement without comments");
    }
    for (String banned :
        new String[] {
          " drop ",
          " delete ",
          " insert ",
          " update ",
          " alter ",
          " truncate ",
          " create ",
          " grant ",
          " revoke "
        }) {
      if ((" " + s + " ").contains(banned)) {
        throw new IllegalArgumentException("DDL/DML is not allowed");
      }
    }
    if (!s.contains("judgment.judgment_main")) {
      throw new IllegalArgumentException("Only " + TABLE + " is allowed");
    }
  }
}
