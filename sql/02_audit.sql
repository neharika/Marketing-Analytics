
-- M2: Marketing Spend Audit
-- Step 1: Inspect tables in the marketing schema

SELECT
    table_schema,
    table_name
FROM information_schema.tables
WHERE table_schema = 'marketing'
  AND table_type = 'BASE TABLE'
ORDER BY table_name;


SELECT
    schemaname,
    relname AS table_name,
    n_live_tup AS estimated_rows
FROM pg_stat_user_tables
WHERE schemaname = 'marketing'
ORDER BY relname;


SELECT
    table_name,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'marketing'
ORDER BY table_name, ordinal_position;


-- Step 2: Inspect sample records from each table

SELECT * FROM marketing.campaigns LIMIT 10;
SELECT * FROM marketing.channels LIMIT 10;
SELECT * FROM marketing.daily_metrics LIMIT 10;
SELECT * FROM marketing.conversions LIMIT 10;
SELECT * FROM marketing.utm_tracking LIMIT 10;



SELECT
    status,
    COUNT(*) AS campaign_count
FROM marketing.campaigns
GROUP BY status
ORDER BY campaign_count DESC;


SELECT
    funnel_stage,
    COUNT(*) AS event_count,
    SUM(conversion_value) AS total_conversion_value
FROM marketing.conversions
GROUP BY funnel_stage
ORDER BY event_count DESC;


SELECT
    campaign_id,
    metric_date,
    COUNT(*) AS record_count
FROM marketing.daily_metrics
GROUP BY campaign_id, metric_date
HAVING COUNT(*) > 1
ORDER BY record_count DESC
LIMIT 20;


SELECT
    COUNT(*) AS total_records,
    COUNT(*) FILTER (WHERE spend = 0) AS zero_spend_records,
    COUNT(*) FILTER (WHERE spend < 0) AS negative_spend_records,
    COUNT(*) FILTER (WHERE spend IS NULL) AS null_spend_records,
    MIN(spend) AS minimum_spend,
    MAX(spend) AS maximum_spend,
    SUM(spend) AS total_recorded_spend
FROM marketing.daily_metrics;


SELECT
    ch.name AS channel,
    COUNT(*) AS total_records,
    COUNT(*) FILTER (WHERE dm.spend = 0) AS zero_spend_records,
    SUM(dm.spend) AS total_spend
FROM marketing.daily_metrics dm
JOIN marketing.campaigns c
    ON dm.campaign_id = c.id
JOIN marketing.channels ch
    ON c.channel_id = ch.id
GROUP BY ch.name
ORDER BY total_spend DESC;



SELECT
    MIN(metric_date) AS first_metric_date,
    MAX(metric_date) AS last_metric_date,
    COUNT(DISTINCT metric_date) AS distinct_days
FROM marketing.daily_metrics;
