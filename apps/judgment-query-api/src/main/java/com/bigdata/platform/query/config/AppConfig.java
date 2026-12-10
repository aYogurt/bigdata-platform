package com.bigdata.platform.query.config;

import org.springframework.boot.context.properties.EnableConfigurationProperties;
import org.springframework.context.annotation.Configuration;

@Configuration
@EnableConfigurationProperties(SparkBridgeProperties.class)
public class AppConfig {
}
