package com.bigdata.platform.query.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "app.spark")
public class SparkBridgeProperties {

  private String dockerBin = "docker";
  private String container = "spark-master";
  private String sqlBin = "spark/bin/spark-sql";
  private int timeoutSeconds = 120;

  public String getDockerBin() {
    return dockerBin;
  }

  public void setDockerBin(String dockerBin) {
    this.dockerBin = dockerBin;
  }

  public String getContainer() {
    return container;
  }

  public void setContainer(String container) {
    this.container = container;
  }

  public String getSqlBin() {
    return sqlBin;
  }

  public void setSqlBin(String sqlBin) {
    this.sqlBin = sqlBin;
  }

  public int getTimeoutSeconds() {
    return timeoutSeconds;
  }

  public void setTimeoutSeconds(int timeoutSeconds) {
    this.timeoutSeconds = timeoutSeconds;
  }
}
