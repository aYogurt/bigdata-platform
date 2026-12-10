# Structured Streaming: Kafka judgment_events -> HDFS JSON
# Run via: spark-submit --packages spark-sql-kafka-0-10_2.12:3.1.1

from pyspark.sql import SparkSession

spark = (
    SparkSession.builder.appName("judgment-kafka-stream")
    .getOrCreate()
)
spark.sparkContext.setLogLevel("WARN")

raw = (
    spark.readStream.format("kafka")
    .option("kafka.bootstrap.servers", "kafka:9092")
    .option("subscribe", "judgment_events")
    .option("startingOffsets", "earliest")
    .load()
)

parsed = raw.selectExpr(
    "CAST(key AS STRING) AS key",
    "CAST(value AS STRING) AS value",
    "topic",
    "partition",
    "offset",
    "timestamp",
)

query = (
    parsed.writeStream.format("json")
    .option("path", "hdfs://namenode:9000/data/judgment/stream/out")
    .option("checkpointLocation", "hdfs://namenode:9000/data/judgment/stream/checkpoint")
    .outputMode("append")
    .trigger(processingTime="5 seconds")
    .start()
)

# Demo window: process then exit (avoid hanging forever in script)
query.awaitTermination(90)
query.stop()
spark.stop()
print("stream demo finished")
