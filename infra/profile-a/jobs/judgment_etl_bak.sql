-- Judgment batch ETL: HDFS JSONL -> flatten -> year-partitioned Parquet table
-- Prerequisite: /data/judgment/raw/judgment_sample.jsonl on HDFS
-- Run: .\scripts\run-judgment-etl.ps1
-- Or: docker cp this file into spark-master and spark-sql -f ...

CREATE DATABASE IF NOT EXISTS judgment;

CREATE OR REPLACE TEMP VIEW judgment_raw AS
SELECT * FROM json.`hdfs://namenode:9000/data/judgment/raw/judgment_sample.jsonl`;

-- Flatten nested court/reason; keep keywords/judges; derive year partition key
CREATE OR REPLACE TEMP VIEW judgment_flat AS
SELECT
  id,
  title,
  caseType,
  judgementType,
  judgementDate,
  publishDate,
  court.name AS court_name,
  reason.name AS reason_name,
  keywords,
  judges,
  substr(judgementDate, 1, 4) AS year
FROM judgment_raw;

-- Persistent table: data files under LOCATION, metadata in Hive Metastore
CREATE TABLE IF NOT EXISTS judgment.judgment_main (
  id STRING,
  title STRING,
  caseType STRING,
  judgementType STRING,
  judgementDate STRING,
  publishDate STRING,
  court_name STRING,
  reason_name STRING,
  keywords ARRAY<STRING>,
  judges ARRAY<STRUCT<id:STRING, name:STRING, type:STRING>>
)
USING PARQUET
PARTITIONED BY (year STRING)
LOCATION 'hdfs://namenode:9000/data/judgment/parquet';

INSERT OVERWRITE TABLE judgment.judgment_main
SELECT
  id, title, caseType, judgementType, judgementDate, publishDate,
  court_name, reason_name, keywords, judges, year
FROM judgment_flat;

-- Smoke check (expect 2)
SELECT count(*) AS cnt FROM judgment.judgment_main;
SELECT id, title, court_name, reason_name, year FROM judgment.judgment_main;
