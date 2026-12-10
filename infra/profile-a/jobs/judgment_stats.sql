-- 3 analysis SQLs on judgment.judgment_main (platform demo, sample has only 2 rows)
-- Run after judgment_etl.sql; use fully-qualified table name (default DB is not judgment)

SELECT year, count(*) AS num
FROM judgment.judgment_main
GROUP BY year;

SELECT court_name, count(*) AS num
FROM judgment.judgment_main
GROUP BY court_name;

SELECT reason_name, count(*) AS num
FROM judgment.judgment_main
GROUP BY reason_name;
