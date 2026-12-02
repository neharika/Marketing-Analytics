
-- M4: Compare monthly channel spend, purchase-event revenue and attributed ROAS.
-- Grain: One row per month and channel.
-- Caveat: October is partial; monthly ROAS is descriptive and does not establish causal performance.

WITH monthly_spend AS (
    SELECT
        DATE_TRUNC('month', dm.metric_date)::date AS report_month,
        ch.name AS channel,
        SUM(dm.spend) AS total_spend
    FROM marketing.daily_metrics dm
    JOIN marketing.campaigns c
        ON dm.campaign_id = c.id
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                             AND DATE '2025-12-31'
    GROUP BY
        DATE_TRUNC('month', dm.metric_date)::date,
        ch.name
),

monthly_purchases AS (
    SELECT
        DATE_TRUNC('month', conv.conversion_date)::date AS report_month,
        ch.name AS channel,
        COUNT(*) AS purchase_events,
        SUM(conv.conversion_value) AS purchase_revenue
    FROM marketing.conversions conv
    JOIN marketing.campaigns c
        ON conv.campaign_id = c.id
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    WHERE conv.conversion_date BETWEEN DATE '2025-10-03'
                                   AND DATE '2025-12-31'
      AND conv.funnel_stage = 'purchase'
    GROUP BY
        DATE_TRUNC('month', conv.conversion_date)::date,
        ch.name
)

SELECT
    COALESCE(s.report_month, p.report_month) AS report_month,
    COALESCE(s.channel, p.channel) AS channel,
    ROUND(COALESCE(s.total_spend, 0), 2) AS total_spend,
    COALESCE(p.purchase_events, 0) AS purchase_events,
    ROUND(COALESCE(p.purchase_revenue, 0), 2) AS purchase_revenue,
    ROUND(
        COALESCE(p.purchase_revenue, 0)
        / NULLIF(s.total_spend, 0),
        4
    ) AS attributed_roas
FROM monthly_spend s
FULL OUTER JOIN monthly_purchases p
    ON s.report_month = p.report_month
   AND s.channel = p.channel
ORDER BY
    report_month,
    channel;

-- M4: Calculate the median, minimum and maximum monthly ROAS across paid channels.
-- Grain: One summary row across paid channel-month observations.
-- Caveat: The median is a relative historical benchmark, not a profitability threshold; spend and purchase revenue are aggregated separately to avoid join fan-out.

WITH monthly_spend AS (
    SELECT
        DATE_TRUNC('month', dm.metric_date)::date AS report_month,
        ch.name AS channel,
        SUM(dm.spend) AS total_spend
    FROM marketing.daily_metrics dm
    JOIN marketing.campaigns c
        ON dm.campaign_id = c.id
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                             AND DATE '2025-12-31'
      AND ch.name <> 'Organic'
    GROUP BY 1, 2
),

monthly_purchases AS (
    SELECT
        DATE_TRUNC('month', conv.conversion_date)::date AS report_month,
        ch.name AS channel,
        SUM(conv.conversion_value) AS purchase_revenue
    FROM marketing.conversions conv
    JOIN marketing.campaigns c
        ON conv.campaign_id = c.id
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    WHERE conv.conversion_date BETWEEN DATE '2025-10-03'
                                   AND DATE '2025-12-31'
      AND conv.funnel_stage = 'purchase'
      AND ch.name <> 'Organic'
    GROUP BY 1, 2
),

monthly_roas AS (
    SELECT
        s.report_month,
        s.channel,
        s.total_spend,
        COALESCE(p.purchase_revenue, 0) AS purchase_revenue,
        COALESCE(p.purchase_revenue, 0)
            / NULLIF(s.total_spend, 0) AS roas
    FROM monthly_spend s
    LEFT JOIN monthly_purchases p
        ON s.report_month = p.report_month
       AND s.channel = p.channel
)

SELECT
    COUNT(*) AS observations,
    ROUND(
        PERCENTILE_CONT(0.5)
        WITHIN GROUP (ORDER BY roas)::numeric,
        4
    ) AS median_monthly_roas,
    ROUND(MIN(roas)::numeric, 4) AS minimum_roas,
    ROUND(MAX(roas)::numeric, 4) AS maximum_roas
FROM monthly_roas
WHERE roas IS NOT NULL;

-- M4: Compare campaign eligibility under alternative minimum-spend thresholds.
-- Grain: One summary row across paid campaigns.
-- Caveat: The 500 and 5,000 floors are operational screening choices, not statistical evidence thresholds.

WITH campaign_spend AS (
    SELECT
        c.id AS campaign_id,
        c.name AS campaign_name,
        ch.name AS channel,
        SUM(dm.spend) AS total_spend
    FROM marketing.campaigns c
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    JOIN marketing.daily_metrics dm
        ON c.id = dm.campaign_id
    WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                             AND DATE '2025-12-31'
    GROUP BY c.id, c.name, ch.name
)
SELECT
    COUNT(*) FILTER (WHERE channel <> 'Organic') AS paid_campaigns,
    COUNT(*) FILTER (
        WHERE channel <> 'Organic' AND total_spend >= 5000
    ) AS campaigns_at_5000_or_more,
    COUNT(*) FILTER (
        WHERE channel <> 'Organic' AND total_spend >= 500
    ) AS campaigns_at_500_or_more,
    COUNT(*) FILTER (
        WHERE channel <> 'Organic'
          AND total_spend >= 500
          AND total_spend < 5000
    ) AS additional_campaigns_between_floors,
    ROUND(
        PERCENTILE_CONT(0.25)
        WITHIN GROUP (
            ORDER BY total_spend
        ) FILTER (WHERE channel <> 'Organic')::numeric,
        2
    ) AS paid_campaign_spend_p25
FROM campaign_spend;

-- M4: Compare the number of paid campaigns meeting alternative spend floors and a minimum of 3 purchase events.
-- Grain: One summary row across paid campaigns.
-- Caveat: Purchase events are not unique customers; eligibility does not establish profitability or statistical significance.

WITH campaign_performance AS (
    SELECT
        c.id AS campaign_id,
        c.name AS campaign_name,
        ch.name AS channel,
        SUM(dm.spend) AS total_spend
    FROM marketing.campaigns c
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    JOIN marketing.daily_metrics dm
        ON c.id = dm.campaign_id
    WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                             AND DATE '2025-12-31'
      AND ch.name <> 'Organic'
    GROUP BY c.id, c.name, ch.name
),
campaign_purchases AS (
    SELECT
        campaign_id,
        COUNT(*) AS purchase_events,
        SUM(conversion_value) AS purchase_revenue
    FROM marketing.conversions
    WHERE conversion_date BETWEEN DATE '2025-10-03'
                              AND DATE '2025-12-31'
      AND funnel_stage = 'purchase'
    GROUP BY campaign_id
),
combined AS (
    SELECT
        cp.*,
        COALESCE(p.purchase_events, 0) AS purchase_events,
        COALESCE(p.purchase_revenue, 0) AS purchase_revenue
    FROM campaign_performance cp
    LEFT JOIN campaign_purchases p
        ON cp.campaign_id = p.campaign_id
)
SELECT
    COUNT(*) FILTER (
        WHERE total_spend >= 5000 AND purchase_events >= 3
    ) AS eligible_at_5000,
    COUNT(*) FILTER (
        WHERE total_spend >= 500 AND purchase_events >= 3
    ) AS eligible_at_500,
    COUNT(*) FILTER (
        WHERE total_spend >= 500
          AND total_spend < 5000
          AND purchase_events >= 3
    ) AS additional_eligible_campaigns,
    COUNT(*) FILTER (
        WHERE total_spend >= 500 AND purchase_events < 3
    ) AS campaigns_with_insufficient_purchase_events
FROM combined;

-- M4: Identify individual paid campaigns eligible under the lower spend floor.
-- Grain: One row per qualifying campaign, ordered by attributed ROAS.
-- Caveat: Requires spend of 500–5,000 and at least 3 purchase events; small event counts do not establish reliable or scalable performance.

WITH campaign_performance AS (
    SELECT
        c.id AS campaign_id,
        c.name AS campaign_name,
        ch.name AS channel,
        SUM(dm.spend) AS total_spend
    FROM marketing.campaigns c
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    JOIN marketing.daily_metrics dm
        ON c.id = dm.campaign_id
    WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                             AND DATE '2025-12-31'
      AND ch.name <> 'Organic'
    GROUP BY c.id, c.name, ch.name
),
campaign_purchases AS (
    SELECT
        campaign_id,
        COUNT(*) AS purchase_events,
        SUM(conversion_value) AS purchase_revenue
    FROM marketing.conversions
    WHERE conversion_date BETWEEN DATE '2025-10-03'
                              AND DATE '2025-12-31'
      AND funnel_stage = 'purchase'
    GROUP BY campaign_id
)
SELECT
    cp.campaign_id,
    cp.campaign_name,
    cp.channel,
    ROUND(cp.total_spend, 2) AS total_spend,
    COALESCE(p.purchase_events, 0) AS purchase_events,
    ROUND(COALESCE(p.purchase_revenue, 0), 2) AS purchase_revenue,
    ROUND(
        COALESCE(p.purchase_revenue, 0)
        / NULLIF(cp.total_spend, 0),
        4
    ) AS attributed_roas
FROM campaign_performance cp
JOIN campaign_purchases p
    ON cp.campaign_id = p.campaign_id
WHERE cp.total_spend >= 500
  AND cp.total_spend < 5000
  AND p.purchase_events >= 3
ORDER BY attributed_roas DESC;

-- M4: Measure each channel's share of total recorded marketing spend.
-- Grain: One row per channel across the reporting period.
-- Caveat: October is partial; spend share describes allocation, not channel effectiveness.

SELECT
    ch.name AS channel,
    ROUND(SUM(dm.spend), 2) AS total_spend,
    ROUND(
        100.0 * SUM(dm.spend)
        / SUM(SUM(dm.spend)) OVER (),
        2
    ) AS spend_share_pct
FROM marketing.daily_metrics dm
JOIN marketing.campaigns c
    ON dm.campaign_id = c.id
JOIN marketing.channels ch
    ON c.channel_id = ch.id
WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                         AND DATE '2025-12-31'
GROUP BY ch.name
ORDER BY total_spend DESC;

-- M4: Compare how recorded spend is distributed across channels each month.
-- Grain: One row per month and channel.
-- Caveat: Monthly shares are descriptive; October is partial and the percentages do not indicate incremental returns.

WITH monthly_channel_spend AS (
    SELECT
        DATE_TRUNC('month', dm.metric_date)::date AS report_month,
        ch.name AS channel,
        SUM(dm.spend) AS monthly_spend
    FROM marketing.daily_metrics dm
    JOIN marketing.campaigns c
        ON dm.campaign_id = c.id
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                             AND DATE '2025-12-31'
    GROUP BY 1, 2
)
SELECT
    report_month,
    channel,
    ROUND(monthly_spend, 2) AS monthly_spend,
    ROUND(
        100.0 * monthly_spend
        / SUM(monthly_spend) OVER (PARTITION BY report_month),
        2
    ) AS monthly_spend_share_pct
FROM monthly_channel_spend
ORDER BY report_month, monthly_spend DESC;

-- M4: Compare channel-level spend with attributed purchase events and purchase revenue.
-- Grain: One row per channel across the reporting period.
-- Caveat: Attribution is campaign-linked, not person-level causal attribution; spend minus purchase revenue is not accounting profit or loss.

WITH channel_performance AS (
    SELECT
        ch.name AS channel,
        SUM(dm.spend) AS total_spend
    FROM marketing.daily_metrics dm
    JOIN marketing.campaigns c
        ON dm.campaign_id = c.id
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                             AND DATE '2025-12-31'
    GROUP BY ch.name
),
channel_purchases AS (
    SELECT
        ch.name AS channel,
        COUNT(*) AS purchase_events,
        SUM(conv.conversion_value) AS purchase_revenue
    FROM marketing.conversions conv
    JOIN marketing.campaigns c
        ON conv.campaign_id = c.id
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    WHERE conv.conversion_date BETWEEN DATE '2025-10-03'
                                   AND DATE '2025-12-31'
      AND conv.funnel_stage = 'purchase'
    GROUP BY ch.name
)
SELECT
    cp.channel,
    ROUND(cp.total_spend, 2) AS total_spend,
    COALESCE(p.purchase_events, 0) AS purchase_events,
    ROUND(COALESCE(p.purchase_revenue, 0), 2) AS purchase_revenue,
    ROUND(
        COALESCE(p.purchase_revenue, 0)
        / NULLIF(cp.total_spend, 0),
        4
    ) AS attributed_roas,
    ROUND(
        cp.total_spend - COALESCE(p.purchase_revenue, 0),
        2
    ) AS spend_minus_purchase_revenue
FROM channel_performance cp
LEFT JOIN channel_purchases p
    ON cp.channel = p.channel
ORDER BY cp.total_spend DESC;

-- M4: Validate the proposed channel budgets against the historical planning envelope.
-- Grain: One row per channel or reserve, plus a total row.
-- Caveat: The reserve is unallocated and is not a marketing channel; the total check validates budget arithmetic, not approval or availability of funds.

WITH allocation AS (
    SELECT *
    FROM (VALUES
        ('Google Ads', 243947.18, 210000.00),
        ('LinkedIn',   195880.09, 120000.00),
        ('Facebook',    98446.83, 140000.00),
        ('Instagram',   75197.32,  60000.00),
        ('Email',        5479.37,  30000.00),
        ('Unallocated Reserve', 0.00, 58950.79)
    ) AS t(channel, current_budget, proposed_budget)
)
SELECT
    channel,
    current_budget,
    proposed_budget,
    ROUND(proposed_budget - current_budget, 2) AS budget_change
FROM allocation

UNION ALL

SELECT
    'TOTAL',
    SUM(current_budget),
    SUM(proposed_budget),
    SUM(proposed_budget - current_budget)
FROM allocation;

-- M4: Estimate purchase revenue by applying historical channel ROAS to proposed channel budgets.
-- Grain: One row per proposed paid channel.
-- Caveat: Assumes historical ROAS remains unchanged; this is a planning scenario, not a causal forecast or profitability estimate.

WITH historical_performance AS (
    SELECT
        ch.name AS channel,
        SUM(dm.spend) AS historical_spend
    FROM marketing.daily_metrics dm
    JOIN marketing.campaigns c
        ON dm.campaign_id = c.id
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                             AND DATE '2025-12-31'
    GROUP BY ch.name
),
historical_purchases AS (
    SELECT
        ch.name AS channel,
        SUM(conv.conversion_value) AS historical_revenue
    FROM marketing.conversions conv
    JOIN marketing.campaigns c
        ON conv.campaign_id = c.id
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    WHERE conv.conversion_date BETWEEN DATE '2025-10-03'
                                   AND DATE '2025-12-31'
      AND conv.funnel_stage = 'purchase'
    GROUP BY ch.name
),
proposed_allocation AS (
    SELECT *
    FROM (VALUES
        ('Google Ads', 210000.00),
        ('LinkedIn',   120000.00),
        ('Facebook',   140000.00),
        ('Instagram',   60000.00),
        ('Email',       30000.00)
    ) AS t(channel, proposed_budget)
)
SELECT
    a.channel,
    ROUND(h.historical_spend, 2) AS historical_spend,
    ROUND(p.historical_revenue, 2) AS historical_revenue,
    ROUND(
        p.historical_revenue / NULLIF(h.historical_spend, 0),
        4
    ) AS historical_roas,
    ROUND(a.proposed_budget, 2) AS proposed_budget,
    ROUND(
        a.proposed_budget *
        p.historical_revenue / NULLIF(h.historical_spend, 0),
        2
    ) AS estimated_revenue
FROM proposed_allocation a
JOIN historical_performance h
    ON a.channel = h.channel
JOIN historical_purchases p
    ON a.channel = p.channel
ORDER BY a.proposed_budget DESC;

-- M4: Compare each channel's share of proposed budget with its share of scenario-estimated revenue.
-- Grain: One row per proposed paid channel.
-- Caveat: Revenue shares inherit the unchanged-historical-ROAS assumption and exclude the unallocated reserve.

WITH historical_performance AS (
    SELECT
        ch.name AS channel,
        SUM(dm.spend) AS historical_spend
    FROM marketing.daily_metrics dm
    JOIN marketing.campaigns c
        ON dm.campaign_id = c.id
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                             AND DATE '2025-12-31'
    GROUP BY ch.name
),
historical_purchases AS (
    SELECT
        ch.name AS channel,
        SUM(conv.conversion_value) AS historical_revenue
    FROM marketing.conversions conv
    JOIN marketing.campaigns c
        ON conv.campaign_id = c.id
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    WHERE conv.conversion_date BETWEEN DATE '2025-10-03'
                                   AND DATE '2025-12-31'
      AND conv.funnel_stage = 'purchase'
    GROUP BY ch.name
),
proposed_allocation AS (
    SELECT *
    FROM (VALUES
        ('Google Ads', 210000.00),
        ('LinkedIn',   120000.00),
        ('Facebook',   140000.00),
        ('Instagram',   60000.00),
        ('Email',       30000.00)
    ) AS t(channel, proposed_budget)
),
channel_estimates AS (
    SELECT
        a.channel,
        a.proposed_budget,
        p.historical_revenue / NULLIF(h.historical_spend, 0)
            AS historical_roas,
        a.proposed_budget *
        p.historical_revenue / NULLIF(h.historical_spend, 0)
            AS estimated_revenue
    FROM proposed_allocation a
    JOIN historical_performance h
        ON a.channel = h.channel
    JOIN historical_purchases p
        ON a.channel = p.channel
)
SELECT
    channel,
    ROUND(proposed_budget, 2) AS proposed_budget,
    ROUND(
        proposed_budget / SUM(proposed_budget) OVER () * 100,
        2
    ) AS budget_share_pct,
    ROUND(estimated_revenue, 2) AS estimated_revenue,
    ROUND(
        estimated_revenue /
        NULLIF(SUM(estimated_revenue) OVER (), 0) * 100,
        2
    ) AS estimated_revenue_share_pct
FROM channel_estimates
ORDER BY estimated_revenue DESC;

-- M4: Stress-test the proposed revenue scenario by reducing Email ROAS by 50%.
-- Grain: One row per proposed paid channel.
-- Caveat: The 50% decline is an illustrative assumption, not a forecast; other channel ROAS values remain unchanged.

WITH historical_performance AS (
    SELECT
        ch.name AS channel,
        SUM(dm.spend) AS historical_spend
    FROM marketing.daily_metrics dm
    JOIN marketing.campaigns c
        ON dm.campaign_id = c.id
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                             AND DATE '2025-12-31'
    GROUP BY ch.name
),
historical_purchases AS (
    SELECT
        ch.name AS channel,
        SUM(conv.conversion_value) AS historical_revenue
    FROM marketing.conversions conv
    JOIN marketing.campaigns c
        ON conv.campaign_id = c.id
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    WHERE conv.conversion_date BETWEEN DATE '2025-10-03'
                                   AND DATE '2025-12-31'
      AND conv.funnel_stage = 'purchase'
    GROUP BY ch.name
),
proposed_allocation AS (
    SELECT *
    FROM (VALUES
        ('Google Ads', 210000.00),
        ('LinkedIn',   120000.00),
        ('Facebook',   140000.00),
        ('Instagram',   60000.00),
        ('Email',       30000.00)
    ) AS t(channel, proposed_budget)
),
scenario_assumptions AS (
    SELECT
        0.50::numeric AS email_roas_decline
),
channel_estimates AS (
    SELECT
        a.channel,
        a.proposed_budget,
        p.historical_revenue / NULLIF(h.historical_spend, 0)
            AS historical_roas,
        CASE
            WHEN a.channel = 'Email'
            THEN
                (p.historical_revenue / NULLIF(h.historical_spend, 0))
                * (1 - s.email_roas_decline)
            ELSE
                p.historical_revenue / NULLIF(h.historical_spend, 0)
        END AS adjusted_roas
    FROM proposed_allocation a
    JOIN historical_performance h
        ON a.channel = h.channel
    JOIN historical_purchases p
        ON a.channel = p.channel
    CROSS JOIN scenario_assumptions s
)
SELECT
    channel,
    ROUND(proposed_budget, 2) AS proposed_budget,
    ROUND(historical_roas, 4) AS historical_roas,
    ROUND(adjusted_roas, 4) AS adjusted_roas,
    ROUND(proposed_budget * adjusted_roas, 2)
        AS revised_estimated_revenue
FROM channel_estimates
ORDER BY revised_estimated_revenue DESC;

-- M4: Compare Email's contribution to total estimated revenue under the base and downside scenarios.
-- Grain: One row per scenario.
-- Caveat: Both scenarios are planning estimates based on historical ROAS assumptions, not realized revenue.

WITH scenario_revenue AS (
    SELECT *
    FROM (VALUES
        ('Historical efficiency', 16371.11, 11260.60),
        ('50% Email ROAS decline', 10740.81, 5630.30)
    ) AS t(
        scenario,
        total_estimated_revenue,
        email_estimated_revenue
    )
)
SELECT
    scenario,
    ROUND(total_estimated_revenue, 2)
        AS total_estimated_revenue,
    ROUND(email_estimated_revenue, 2)
        AS email_estimated_revenue,
    ROUND(
        email_estimated_revenue /
        NULLIF(total_estimated_revenue, 0) * 100,
        2
    ) AS email_revenue_dependency_pct
FROM scenario_revenue;

-- M4: Inventory the base tables available in the marketing schema.
-- Grain: One row per base table.
-- Caveat: Schema inventory only; it does not establish whether a table contains usable Email delivery or engagement metrics.

SELECT
    table_name
FROM information_schema.tables
WHERE table_schema = 'marketing'
  AND table_type = 'BASE TABLE'
ORDER BY table_name;

-- M4: Inspect the columns and data types of tables relevant to campaign and Email diagnostics.
-- Grain: One row per column in the selected tables.
-- Caveat: Column presence does not guarantee complete, populated or reliable measurement data.

SELECT
    table_name,
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'marketing'
  AND table_name IN (
      'campaigns',
      'conversions',
      'daily_metrics',
      'utm_tracking'
  )
ORDER BY table_name, ordinal_position;

-- M4: List Email campaigns with their campaign type, dates, status and channel.
-- Grain: One row per Email campaign.
-- Caveat: Uses campaign metadata across all available dates, not only the M3 reporting period.

SELECT
    c.id AS campaign_id,
    c.name AS campaign_name,
    c.campaign_type,
    c.start_date,
    c.end_date,
    c.status,
    ch.name AS channel
FROM marketing.campaigns c
JOIN marketing.channels ch
    ON c.channel_id = ch.id
WHERE LOWER(ch.name) = 'email'
ORDER BY c.start_date;

-- M4: Compare historical Email campaign spend, clicks, impressions, recorded conversions and purchase outcomes.
-- Grain: One row per Email campaign across all available dates.
-- Caveat: Daily-metric conversions and purchase events are different measures; delivery, bounce, open and unsubscribe metrics are not established here.

WITH email_spend AS (
    SELECT
        dm.campaign_id,
        SUM(dm.spend) AS total_spend,
        SUM(dm.clicks) AS total_clicks,
        SUM(dm.impressions) AS total_impressions,
        SUM(dm.conversions) AS recorded_conversions
    FROM marketing.daily_metrics dm
    GROUP BY dm.campaign_id
),

email_purchases AS (
    SELECT
        cv.campaign_id,
        COUNT(*) AS purchase_events,
        SUM(cv.conversion_value) AS purchase_revenue
    FROM marketing.conversions cv
    WHERE LOWER(cv.funnel_stage) = 'purchase'
    GROUP BY cv.campaign_id
)

SELECT
    c.id AS campaign_id,
    c.name AS campaign_name,
    c.campaign_type,
    c.status,
    COALESCE(s.total_spend, 0) AS spend,
    COALESCE(s.total_clicks, 0) AS clicks,
    COALESCE(s.total_impressions, 0) AS impressions,
    COALESCE(s.recorded_conversions, 0) AS recorded_conversions,
    COALESCE(p.purchase_events, 0) AS purchase_events,
    COALESCE(p.purchase_revenue, 0) AS purchase_revenue,
    ROUND(
        COALESCE(p.purchase_revenue, 0)
        / NULLIF(s.total_spend, 0),
        4
    ) AS roas
FROM marketing.campaigns c
JOIN marketing.channels ch
    ON c.channel_id = ch.id
LEFT JOIN email_spend s
    ON c.id = s.campaign_id
LEFT JOIN email_purchases p
    ON c.id = p.campaign_id
WHERE LOWER(ch.name) = 'email'
ORDER BY spend DESC;

-- M4: Examine the dates and value of Campaign 34 purchase events.
-- Grain: One row per purchase-event date.
-- Caveat: Event counts are not unique customers or proof of incremental conversions.

SELECT
    conversion_date,
    COUNT(*) AS purchase_events,
    SUM(conversion_value) AS purchase_revenue
FROM marketing.conversions
WHERE campaign_id = 34
  AND LOWER(funnel_stage) = 'purchase'
GROUP BY conversion_date
ORDER BY conversion_date;

-- M4: Examine Campaign 34 daily spend, clicks, impressions and recorded conversions.
-- Grain: One row per metric date.
-- Caveat: Recorded daily conversions may differ from purchase-event counts because the measures have different definitions.

SELECT
    metric_date,
    SUM(spend) AS daily_spend,
    SUM(clicks) AS daily_clicks,
    SUM(impressions) AS daily_impressions,
    SUM(conversions) AS recorded_conversions
FROM marketing.daily_metrics
WHERE campaign_id = 34
GROUP BY metric_date
ORDER BY metric_date;

-- M4: Inspect Campaign 34 event counts and recorded values by funnel stage.
-- Grain: One row per funnel stage.
-- Caveat: Funnel-stage values should not be summed and treated as distinct purchase revenue.

SELECT
    funnel_stage,
    COUNT(*) AS event_count,
    SUM(conversion_value) AS total_conversion_value
FROM marketing.conversions
WHERE campaign_id = 34
GROUP BY funnel_stage
ORDER BY event_count DESC;

-- M4: Isolate Campaign 34 daily recorded conversions for comparison with purchase events.
-- Grain: One row per metric date.
-- Caveat: Daily-metric conversions and purchase events are separate measures and may not reconcile.

SELECT
    metric_date,
    SUM(conversions) AS daily_metric_conversions
FROM marketing.daily_metrics
WHERE campaign_id = 34
GROUP BY metric_date
ORDER BY metric_date;

-- M4: Examine LinkedIn campaign spend, traffic metrics and attributed purchase outcomes.
-- Grain: One row per LinkedIn campaign across the M3 reporting period.
-- Caveat: Campaign-linked purchase attribution may understate delayed B2B outcomes and does not measure the full sales pipeline.

WITH campaign_spend AS (
    SELECT
        campaign_id,
        SUM(spend) AS total_spend,
        SUM(clicks) AS total_clicks,
        SUM(impressions) AS total_impressions
    FROM marketing.daily_metrics
    WHERE metric_date BETWEEN DATE '2025-10-03'
                          AND DATE '2025-12-31'
    GROUP BY campaign_id
),
campaign_purchases AS (
    SELECT
        campaign_id,
        COUNT(*) AS purchase_events,
        SUM(conversion_value) AS purchase_revenue
    FROM marketing.conversions
    WHERE LOWER(funnel_stage) = 'purchase'
      AND conversion_date BETWEEN DATE '2025-10-03'
                              AND DATE '2025-12-31'
    GROUP BY campaign_id
)
SELECT
    c.id AS campaign_id,
    c.name AS campaign_name,
    c.campaign_type,
    c.status,
    COALESCE(s.total_spend, 0) AS spend,
    COALESCE(s.total_clicks, 0) AS clicks,
    COALESCE(s.total_impressions, 0) AS impressions,
    COALESCE(p.purchase_events, 0) AS purchase_events,
    COALESCE(p.purchase_revenue, 0) AS purchase_revenue,
    ROUND(
        COALESCE(p.purchase_revenue, 0)
        / NULLIF(s.total_spend, 0),
        4
    ) AS roas
FROM marketing.campaigns c
JOIN marketing.channels ch
    ON c.channel_id = ch.id
LEFT JOIN campaign_spend s
    ON c.id = s.campaign_id
LEFT JOIN campaign_purchases p
    ON c.id = p.campaign_id
WHERE LOWER(ch.name) = 'linkedin'
  AND COALESCE(s.total_spend, 0) > 0
ORDER BY spend DESC;

-- M4: Examine Google Ads campaign spend, traffic metrics and attributed purchase outcomes.
-- Grain: One row per Google Ads campaign across the M3 reporting period.
-- Caveat: Campaign-linked purchase attribution does not establish incremental revenue or account for the full customer journey.

WITH campaign_spend AS (
    SELECT
        campaign_id,
        SUM(spend) AS total_spend,
        SUM(clicks) AS total_clicks,
        SUM(impressions) AS total_impressions
    FROM marketing.daily_metrics
    WHERE metric_date BETWEEN DATE '2025-10-03'
                          AND DATE '2025-12-31'
    GROUP BY campaign_id
),
campaign_purchases AS (
    SELECT
        campaign_id,
        COUNT(*) AS purchase_events,
        SUM(conversion_value) AS purchase_revenue
    FROM marketing.conversions
    WHERE LOWER(funnel_stage) = 'purchase'
      AND conversion_date BETWEEN DATE '2025-10-03'
                              AND DATE '2025-12-31'
    GROUP BY campaign_id
)
SELECT
    c.id AS campaign_id,
    c.name AS campaign_name,
    c.campaign_type,
    c.status,
    COALESCE(s.total_spend, 0) AS spend,
    COALESCE(s.total_clicks, 0) AS clicks,
    COALESCE(s.total_impressions, 0) AS impressions,
    COALESCE(p.purchase_events, 0) AS purchase_events,
    COALESCE(p.purchase_revenue, 0) AS purchase_revenue,
    ROUND(
        COALESCE(p.purchase_revenue, 0)
        / NULLIF(s.total_spend, 0),
        4
    ) AS roas
FROM marketing.campaigns c
JOIN marketing.channels ch
    ON c.channel_id = ch.id
LEFT JOIN campaign_spend s
    ON c.id = s.campaign_id
LEFT JOIN campaign_purchases p
    ON c.id = p.campaign_id
WHERE LOWER(ch.name) = 'google ads'
  AND COALESCE(s.total_spend, 0) > 0
ORDER BY spend DESC;

-- M4: Examine Facebook campaign spend, traffic metrics and attributed purchase outcomes.
-- Grain: One row per Facebook campaign across the M3 reporting period.
-- Caveat: Campaign-linked purchase attribution does not establish incremental revenue or account for the full customer journey.

WITH campaign_spend AS (
    SELECT
        campaign_id,
        SUM(spend) AS total_spend,
        SUM(clicks) AS total_clicks,
        SUM(impressions) AS total_impressions
    FROM marketing.daily_metrics
    WHERE metric_date BETWEEN DATE '2025-10-03'
                          AND DATE '2025-12-31'
    GROUP BY campaign_id
),
campaign_purchases AS (
    SELECT
        campaign_id,
        COUNT(*) AS purchase_events,
        SUM(conversion_value) AS purchase_revenue
    FROM marketing.conversions
    WHERE LOWER(funnel_stage) = 'purchase'
      AND conversion_date BETWEEN DATE '2025-10-03'
                              AND DATE '2025-12-31'
    GROUP BY campaign_id
)
SELECT
    c.id AS campaign_id,
    c.name AS campaign_name,
    c.campaign_type,
    c.status,
    COALESCE(s.total_spend, 0) AS spend,
    COALESCE(s.total_clicks, 0) AS clicks,
    COALESCE(s.total_impressions, 0) AS impressions,
    COALESCE(p.purchase_events, 0) AS purchase_events,
    COALESCE(p.purchase_revenue, 0) AS purchase_revenue,
    ROUND(
        COALESCE(p.purchase_revenue, 0)
        / NULLIF(s.total_spend, 0),
        4
    ) AS roas
FROM marketing.campaigns c
JOIN marketing.channels ch
    ON c.channel_id = ch.id
LEFT JOIN campaign_spend s
    ON c.id = s.campaign_id
LEFT JOIN campaign_purchases p
    ON c.id = p.campaign_id
WHERE LOWER(ch.name) = 'facebook'
  AND COALESCE(s.total_spend, 0) > 0
ORDER BY spend DESC;

-- M4: Examine Instagram campaign spend, traffic metrics and attributed purchase outcomes.
-- Grain: One row per Instagram campaign across the M3 reporting period.
-- Caveat: Campaign-linked purchase attribution does not establish incremental revenue or account for the full customer journey.

WITH campaign_spend AS (
    SELECT
        campaign_id,
        SUM(spend) AS total_spend,
        SUM(clicks) AS total_clicks,
        SUM(impressions) AS total_impressions
    FROM marketing.daily_metrics
    WHERE metric_date BETWEEN DATE '2025-10-03'
                          AND DATE '2025-12-31'
    GROUP BY campaign_id
),
campaign_purchases AS (
    SELECT
        campaign_id,
        COUNT(*) AS purchase_events,
        SUM(conversion_value) AS purchase_revenue
    FROM marketing.conversions
    WHERE LOWER(funnel_stage) = 'purchase'
      AND conversion_date BETWEEN DATE '2025-10-03'
                              AND DATE '2025-12-31'
    GROUP BY campaign_id
)
SELECT
    c.id AS campaign_id,
    c.name AS campaign_name,
    c.campaign_type,
    c.status,
    COALESCE(s.total_spend, 0) AS spend,
    COALESCE(s.total_clicks, 0) AS clicks,
    COALESCE(s.total_impressions, 0) AS impressions,
    COALESCE(p.purchase_events, 0) AS purchase_events,
    COALESCE(p.purchase_revenue, 0) AS purchase_revenue,
    ROUND(
        COALESCE(p.purchase_revenue, 0)
        / NULLIF(s.total_spend, 0),
        4
    ) AS roas
FROM marketing.campaigns c
JOIN marketing.channels ch
    ON c.channel_id = ch.id
LEFT JOIN campaign_spend s
    ON c.id = s.campaign_id
LEFT JOIN campaign_purchases p
    ON c.id = p.campaign_id
WHERE LOWER(ch.name) = 'instagram'
  AND COALESCE(s.total_spend, 0) > 0
ORDER BY spend DESC;

-- M4: Compare historical channel performance with the proposed budget allocation.
-- Grain: One row per paid channel, plus a total row.
-- Caveat: Applies historical M3 ROAS to proposed budgets; this is a planning scenario, not a causal forecast. The 58,950.79 reserve is excluded, and Email expansion is conditional, with only 5,000 initially authorized.

WITH channel_spend AS (
    SELECT
        c.id AS campaign_id,
        ch.name AS channel,
        SUM(dm.spend) AS spend
    FROM marketing.daily_metrics dm
    JOIN marketing.campaigns c
        ON dm.campaign_id = c.id
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                             AND DATE '2025-12-31'
    GROUP BY c.id, ch.name
),
channel_purchases AS (
    SELECT
        c.id AS campaign_id,
        ch.name AS channel,
        COUNT(*) AS purchase_events,
        SUM(cv.conversion_value) AS purchase_revenue
    FROM marketing.conversions cv
    JOIN marketing.campaigns c
        ON cv.campaign_id = c.id
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    WHERE LOWER(cv.funnel_stage) = 'purchase'
      AND cv.conversion_date BETWEEN DATE '2025-10-03'
                                 AND DATE '2025-12-31'
    GROUP BY c.id, ch.name
),
historical_channel_performance AS (
    SELECT
        s.channel,
        SUM(s.spend) AS current_spend,
        COALESCE(SUM(p.purchase_revenue), 0) AS historical_revenue,
        COALESCE(SUM(p.purchase_revenue), 0)
            / NULLIF(SUM(s.spend), 0) AS historical_roas
    FROM channel_spend s
    LEFT JOIN channel_purchases p
        ON s.campaign_id = p.campaign_id
    GROUP BY s.channel
),
proposed_allocation AS (
    SELECT *
    FROM (VALUES
        ('Google Ads', 210000.00::numeric),
        ('LinkedIn',   120000.00::numeric),
        ('Facebook',   140000.00::numeric),
        ('Instagram',   60000.00::numeric),
        ('Email',       30000.00::numeric)
    ) AS v(channel, proposed_budget)
),
scenario AS (
    SELECT
        h.channel,
        h.current_spend,
        h.historical_revenue,
        h.historical_roas,
        a.proposed_budget,
        a.proposed_budget * h.historical_roas
            AS projected_revenue
    FROM historical_channel_performance h
    JOIN proposed_allocation a
        ON LOWER(h.channel) = LOWER(a.channel)
)
SELECT
    channel,
    ROUND(current_spend, 2) AS current_spend,
    ROUND(historical_roas, 4) AS historical_roas,
    ROUND(historical_revenue, 2) AS baseline_revenue,
    ROUND(proposed_budget, 2) AS proposed_budget,
    ROUND(projected_revenue, 2) AS projected_revenue,
    ROUND(proposed_budget - current_spend, 2) AS budget_change
FROM scenario

UNION ALL

SELECT
    'TOTAL',
    ROUND(SUM(current_spend), 2),
    NULL,
    ROUND(SUM(historical_revenue), 2),
    ROUND(SUM(proposed_budget), 2),
    ROUND(SUM(projected_revenue), 2),
    ROUND(SUM(proposed_budget - current_spend), 2)
FROM scenario
ORDER BY channel;