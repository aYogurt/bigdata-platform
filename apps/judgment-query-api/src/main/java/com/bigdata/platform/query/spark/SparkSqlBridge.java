package com.bigdata.platform.query.spark;

import com.bigdata.platform.query.config.SparkBridgeProperties;
import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.TimeUnit;
import org.springframework.stereotype.Component;

/**
 * Runs whitelist SQL via {@code docker exec spark-master spark-sql -e ...}.
 * Suited for local Profile A demo (JDK17-friendly; no Hive JDBC tools.jar).
 */
@Component
public class SparkSqlBridge {

  private final SparkBridgeProperties props;

  public SparkSqlBridge(SparkBridgeProperties props) {
    this.props = props;
  }

  public List<Map<String, Object>> query(String sql, List<String> columns) {
    List<String> cmd =
        List.of(
            props.getDockerBin(),
            "exec",
            props.getContainer(),
            props.getSqlBin(),
            "-S",
            "-e",
            sql);

    ProcessBuilder pb = new ProcessBuilder(cmd);
    pb.redirectErrorStream(true);
    try {
      Process p = pb.start();

      // Drain stdout while the process runs to avoid pipe-buffer deadlock
      // (waitFor-then-read can hang until timeout even after Spark FINISHED).
      StringBuilder out = new StringBuilder();
      Thread reader =
          new Thread(
              () -> {
                try (BufferedReader br =
                    new BufferedReader(
                        new InputStreamReader(p.getInputStream(), StandardCharsets.UTF_8))) {
                  String line;
                  while ((line = br.readLine()) != null) {
                    if (out.length() > 0) {
                      out.append('\n');
                    }
                    out.append(line);
                  }
                } catch (Exception ignored) {
                  // process destroyed / stream closed
                }
              },
              "spark-sql-stdout");
      reader.setDaemon(true);
      reader.start();

      boolean finished = p.waitFor(props.getTimeoutSeconds(), TimeUnit.SECONDS);
      if (!finished) {
        p.destroyForcibly();
        reader.join(2000);
        throw new IllegalStateException(
            "spark-sql timed out after " + props.getTimeoutSeconds() + "s");
      }
      reader.join(5000);
      String output = out.toString();

      if (p.exitValue() != 0) {
        throw new IllegalStateException("spark-sql exit " + p.exitValue() + ": " + trim(output));
      }
      return parseRows(output, columns);
    } catch (IllegalStateException e) {
      throw e;
    } catch (Exception e) {
      throw new IllegalStateException("Failed to run spark-sql: " + e.getMessage(), e);
    }
  }

  static List<Map<String, Object>> parseRows(String output, List<String> columns) {
    List<Map<String, Object>> rows = new ArrayList<>();
    for (String line : output.split("\n")) {
      String t = line.trim();
      if (t.isEmpty()) {
        continue;
      }
      if (t.startsWith("Time taken")
          || t.startsWith("Spark master")
          || t.startsWith("Setting default")
          || t.startsWith("Using Spark")
          || t.startsWith("WARN")
          || t.startsWith("INFO")
          || t.startsWith("26/")
          || t.startsWith("To adjust")
          || t.contains("NativeCodeLoader")
          || t.contains("METASTORE_FILTER")) {
        continue;
      }
      String[] parts = line.split("\t", -1);
      if (parts.length == 1 && columns.size() > 1) {
        parts = line.split("\\s{2,}", -1);
      }
      Map<String, Object> row = new LinkedHashMap<>();
      for (int i = 0; i < columns.size(); i++) {
        String val = i < parts.length ? parts[i].trim() : null;
        row.put(columns.get(i), val);
      }
      rows.add(row);
    }
    return rows;
  }

  private static String trim(String s) {
    if (s == null) {
      return "";
    }
    return s.length() > 800 ? s.substring(0, 800) + "..." : s;
  }
}
