-- M2: Marketing Spend Audit
--
-- REPORTING WINDOW
-- Latest available metric date: 2025-12-31
-- Reporting window: 2025-10-03 to 2025-12-31 (90 calendar days inclusive)
-- Start date = reporting cutoff - 89 days.
--
-- INCLUSION AND EXCLUSION RULES
-- 1. Include active, paused, and completed campaigns with recorded metrics.
-- 2. No explicit test-campaign indicator exists; no campaigns excluded as tests.
-- 3. Retain Organic campaigns and zero-spend records in channel reporting.
-- 4. Refunds and failed payments are not represented in the available schema;
--    no adjustments are made for them.
--
-- MEASUREMENT DEFINITIONS
-- Actual spend = daily_metrics.spend.
-- Campaign budget is planned allocation, not actual spend.
-- Currency is unverified; monetary values are reported without a currency label.
-- Daily aggregate conversions and event-level funnel events are kept separate.
--
-- BASELINE
-- Total recorded spend for the reporting period: 618,950.79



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



-- M2: Official 90-day marketing spend baseline
-- Reporting period: 03 October 2025 - 31 December 2025
-- Include all campaign statuses.

SELECT
    ch.name AS channel,
    COUNT(*) AS daily_records,
    COUNT(DISTINCT c.id) AS campaigns,
    SUM(dm.spend) AS total_spend
FROM marketing.daily_metrics dm
JOIN marketing.campaigns c
    ON dm.campaign_id = c.id
JOIN marketing.channels ch
    ON c.channel_id = ch.id
WHERE dm.metric_date >= DATE '2025-10-03'
  AND dm.metric_date <= DATE '2025-12-31'
GROUP BY ch.name
ORDER BY total_spend DESC;



-- M2: Top 10 highest-spending campaigns
-- Reporting period: 03 October - 31 December 2025

SELECT
    c.id AS campaign_id,
    c.name AS campaign_name,
    ch.name AS channel,
    c.status,
    SUM(dm.spend) AS total_spend,
    ROUND(
        SUM(dm.spend) * 100.0 /
        SUM(SUM(dm.spend)) OVER (),
        2
    ) AS spend_share_pct,
    COUNT(*) AS metric_days
FROM marketing.daily_metrics dm
JOIN marketing.campaigns c
    ON dm.campaign_id = c.id
JOIN marketing.channels ch
    ON c.channel_id = ch.id
WHERE dm.metric_date >= DATE '2025-10-03'
  AND dm.metric_date <= DATE '2025-12-31'
GROUP BY
    c.id,
    c.name,
    ch.name,
    c.status
ORDER BY total_spend DESC
LIMIT 10;



-- M2: Monthly marketing spend by channel

SELECT
    DATE_TRUNC('month', dm.metric_date)::date AS spend_month,
    ch.name AS channel,
    SUM(dm.spend) AS monthly_spend,
    COUNT(DISTINCT c.id) AS campaigns,
    COUNT(DISTINCT dm.metric_date) AS channel_reporting_days
FROM marketing.daily_metrics dm
JOIN marketing.campaigns c
    ON dm.campaign_id = c.id
JOIN marketing.channels ch
    ON c.channel_id = ch.id
WHERE dm.metric_date >= DATE '2025-10-03'
  AND dm.metric_date <= DATE '2025-12-31'
GROUP BY
    DATE_TRUNC('month', dm.metric_date),
    ch.name
ORDER BY
    spend_month,
    monthly_spend DESC;



-- M2: Identify campaigns with spend but no recorded conversions

SELECT
    c.id AS campaign_id,
    c.name AS campaign_name,
    ch.name AS channel,
    c.status,
    MIN(dm.metric_date) AS first_metric_date,
    MAX(dm.metric_date) AS last_metric_date,
    COUNT(*) AS metric_days,
    SUM(dm.spend) AS total_spend,
    SUM(dm.conversions) AS total_conversions
FROM marketing.daily_metrics dm
JOIN marketing.campaigns c
    ON dm.campaign_id = c.id
JOIN marketing.channels ch
    ON c.channel_id = ch.id
WHERE dm.metric_date >= DATE '2025-10-03'
  AND dm.metric_date <= DATE '2025-12-31'
GROUP BY
    c.id,
    c.name,
    ch.name,
    c.status
HAVING SUM(dm.spend) > 0
   AND SUM(dm.conversions) = 0
ORDER BY total_spend DESC;



-- M2: Reconcile daily metrics with event-level conversions

WITH zero_conversion_campaigns AS (
    SELECT
        c.id AS campaign_id,
        c.name AS campaign_name,
        ch.name AS channel,
        SUM(dm.spend) AS total_spend,
        SUM(dm.conversions) AS daily_metric_conversions
    FROM marketing.daily_metrics dm
    JOIN marketing.campaigns c
        ON dm.campaign_id = c.id
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                             AND DATE '2025-12-31'
    GROUP BY c.id, c.name, ch.name
    HAVING SUM(dm.spend) > 0
       AND SUM(dm.conversions) = 0
),
event_counts AS (
    SELECT
        campaign_id,
        COUNT(*) AS total_events,
        COUNT(*) FILTER (
            WHERE funnel_stage = 'impression'
        ) AS impressions,
        COUNT(*) FILTER (
            WHERE funnel_stage = 'click'
        ) AS clicks,
        COUNT(*) FILTER (
            WHERE funnel_stage = 'conversion'
        ) AS conversions,
        COUNT(*) FILTER (
            WHERE funnel_stage = 'purchase'
        ) AS purchases
    FROM marketing.conversions
    WHERE conversion_date BETWEEN DATE '2025-10-03'
                              AND DATE '2025-12-31'
    GROUP BY campaign_id
)
SELECT
    z.campaign_id,
    z.campaign_name,
    z.total_spend,
    z.daily_metric_conversions,
    COALESCE(e.total_events, 0) AS event_records,
    COALESCE(e.impressions, 0) AS impressions,
    COALESCE(e.clicks, 0) AS clicks,
    COALESCE(e.conversions, 0) AS conversions,
    COALESCE(e.purchases, 0) AS purchases
FROM zero_conversion_campaigns z
LEFT JOIN event_counts e
    ON z.campaign_id = e.campaign_id
ORDER BY z.total_spend DESC;



-- M2: Check missing dates in the audit period

WITH expected_dates AS (
    SELECT generate_series(
        DATE '2025-10-03',
        DATE '2025-12-31',
        INTERVAL '1 day'
    )::date AS metric_date
),
actual_dates AS (
    SELECT DISTINCT metric_date
    FROM marketing.daily_metrics
    WHERE metric_date >= DATE '2025-10-03'
      AND metric_date <= DATE '2025-12-31'
)
SELECT
    e.metric_date AS missing_date
FROM expected_dates e
LEFT JOIN actual_dates a
    ON e.metric_date = a.metric_date
WHERE a.metric_date IS NULL
ORDER BY e.metric_date;


-- M2: Inspect campaign types and possible test campaigns

SELECT
    campaign_type,
    status,
    COUNT(*) AS campaign_count,
    STRING_AGG(name, ', ' ORDER BY name) AS campaign_names
FROM marketing.campaigns
GROUP BY campaign_type, status
ORDER BY campaign_type, status;