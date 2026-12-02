-- M3: Profile daily revenue availability and completeness.
-- Grain: One summary row across all daily metric records in the analysis period.
-- Caveat: Recorded revenue availability does not establish purchase attribution or realised business revenue.

SELECT
    COUNT(*) AS total_records,
    COUNT(revenue) AS records_with_revenue,
    COUNT(*) FILTER (
        WHERE revenue IS NULL
    ) AS null_revenue_records,
    COUNT(*) FILTER (
        WHERE revenue = 0
    ) AS zero_revenue_records,
    SUM(revenue) AS total_recorded_revenue,
    MIN(revenue) AS minimum_revenue,
    MAX(revenue) AS maximum_revenue
FROM marketing.daily_metrics
WHERE metric_date BETWEEN DATE '2025-10-03'
                      AND DATE '2025-12-31';


-- M3: Profile funnel event volume, event value and UTM attribution completeness.
-- Grain: One row per funnel stage across the analysis period.
-- Caveat: Event counts are not unique customers, and event values should not be summed across funnel stages as revenue.

SELECT
    funnel_stage,
    COUNT(*) AS event_count,
    COUNT(DISTINCT campaign_id) AS campaigns,
    SUM(conversion_value) AS total_event_value,
    COUNT(*) FILTER (
        WHERE utm_source IS NULL
    ) AS missing_utm_source,
    COUNT(*) FILTER (
        WHERE utm_medium IS NULL
    ) AS missing_utm_medium,
    COUNT(*) FILTER (
        WHERE utm_campaign IS NULL
    ) AS missing_utm_campaign
FROM marketing.conversions
WHERE conversion_date BETWEEN DATE '2025-10-03'
                          AND DATE '2025-12-31'
GROUP BY funnel_stage
ORDER BY event_count DESC;


-- M3: Compare campaign-level daily aggregate revenue with attributed purchase-event value.
-- Grain: One row per campaign, combining separately aggregated daily metrics and purchase events.
-- Caveat: These are different measurement sources; their values are not interchangeable or additive.

WITH daily_campaign AS (
    SELECT
        campaign_id,
        SUM(spend) AS total_spend,
        SUM(revenue) AS daily_revenue
    FROM marketing.daily_metrics
    WHERE metric_date BETWEEN DATE '2025-10-03'
                          AND DATE '2025-12-31'
    GROUP BY campaign_id
),
purchase_campaign AS (
    SELECT
        campaign_id,
        COUNT(*) AS purchase_events,
        SUM(conversion_value) AS purchase_event_value
    FROM marketing.conversions
    WHERE conversion_date BETWEEN DATE '2025-10-03'
                              AND DATE '2025-12-31'
      AND funnel_stage = 'purchase'
    GROUP BY campaign_id
)
SELECT
    c.id AS campaign_id,
    c.name AS campaign_name,
    ch.name AS channel,
    COALESCE(d.total_spend, 0) AS total_spend,
    COALESCE(d.daily_revenue, 0) AS daily_revenue,
    COALESCE(p.purchase_events, 0) AS purchase_events,
    COALESCE(p.purchase_event_value, 0) AS purchase_event_value
FROM marketing.campaigns c
JOIN marketing.channels ch
    ON c.channel_id = ch.id
LEFT JOIN daily_campaign d
    ON c.id = d.campaign_id
LEFT JOIN purchase_campaign p
    ON c.id = p.campaign_id
WHERE d.campaign_id IS NOT NULL
   OR p.campaign_id IS NOT NULL
ORDER BY daily_revenue DESC;


-- M3: Identify channels recording revenue on days with zero recorded campaign spend.
-- Grain: One row per channel across the analysis period.
-- Caveat: Zero daily spend does not establish that the associated revenue was organic or caused by another channel.

SELECT
    ch.name AS channel,
    COUNT(*) AS metric_records,
    COUNT(*) FILTER (
        WHERE dm.spend = 0
    ) AS zero_spend_records,
    SUM(dm.spend) AS total_spend,
    SUM(dm.revenue) AS total_daily_revenue,
    COUNT(*) FILTER (
        WHERE dm.spend = 0
          AND dm.revenue > 0
    ) AS zero_spend_revenue_records,
    SUM(dm.revenue) FILTER (
        WHERE dm.spend = 0
    ) AS revenue_on_zero_spend_records,
    SUM(dm.revenue) FILTER (
        WHERE dm.spend > 0
    ) AS revenue_on_spend_records
FROM marketing.daily_metrics dm
JOIN marketing.campaigns c
    ON dm.campaign_id = c.id
JOIN marketing.channels ch
    ON c.channel_id = ch.id
WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                         AND DATE '2025-12-31'
GROUP BY ch.name
ORDER BY total_daily_revenue DESC;


-- M3: Examine purchase-event attribution completeness and revenue by UTM source and medium.
-- Grain: One row per UTM source-medium combination.
-- Caveat: Purchase events are not unique customers, and UTM attribution does not establish causal channel impact.

SELECT
    utm_source,
    utm_medium,
    COUNT(*) AS purchase_events,
    COUNT(DISTINCT campaign_id) AS campaigns,
    SUM(conversion_value) AS purchase_revenue
FROM marketing.conversions
WHERE conversion_date BETWEEN DATE '2025-10-03'
                          AND DATE '2025-12-31'
  AND funnel_stage = 'purchase'
GROUP BY
    utm_source,
    utm_medium
ORDER BY purchase_revenue DESC;

-- M3: Evaluate channel-level spend, clicks and campaign-linked purchase performance.
-- Grain: One row per marketing channel, aggregating campaign-level spend and purchase events.
-- Caveat: ROAS and cost per purchase event use attributed purchase events, not unique customers or proven incremental conversions.

WITH campaign_performance AS (
    SELECT
        c.id AS campaign_id,
        ch.name AS channel,
        SUM(dm.spend) AS total_spend,
        SUM(dm.clicks) AS total_clicks
    FROM marketing.campaigns c
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    JOIN marketing.daily_metrics dm
        ON c.id = dm.campaign_id
    WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                             AND DATE '2025-12-31'
    GROUP BY c.id, ch.name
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
    cp.channel,
    COUNT(*) AS campaigns,
    SUM(cp.total_spend) AS total_spend,
    SUM(cp.total_clicks) AS total_clicks,
    SUM(COALESCE(p.purchase_events, 0)) AS purchase_events,
    SUM(COALESCE(p.purchase_revenue, 0)) AS purchase_revenue,

    ROUND(
        SUM(COALESCE(p.purchase_revenue, 0))
        / NULLIF(SUM(cp.total_spend), 0),
        4
    ) AS attributed_roas,

CASE
    WHEN SUM(cp.total_spend) = 0 THEN NULL
    ELSE ROUND(
        SUM(cp.total_spend)
        / NULLIF(SUM(COALESCE(p.purchase_events, 0)), 0),
        2
    )
END AS cost_per_purchase_event,

    ROUND(
        100.0 * SUM(COALESCE(p.purchase_events, 0))
        / NULLIF(SUM(cp.total_clicks), 0),
        2
    ) AS purchase_events_per_100_clicks

FROM campaign_performance cp
LEFT JOIN campaign_purchases p
    ON cp.campaign_id = p.campaign_id
GROUP BY cp.channel
ORDER BY attributed_roas DESC NULLS LAST;

-- M3: Check whether purchase-event UTM source and medium values align with the campaign's assigned channel.
-- Grain: One row per campaign channel and UTM source-medium combination.
-- Caveat: A UTM match validates naming consistency, not the accuracy or causal validity of attribution.

SELECT
    ch.name AS campaign_channel,
    LOWER(cv.utm_source) AS utm_source,
    LOWER(cv.utm_medium) AS utm_medium,
    COUNT(*) AS purchase_events,
    SUM(cv.conversion_value) AS purchase_revenue,
    CASE
        WHEN ch.name = 'Google Ads'
             AND LOWER(cv.utm_source) = 'google'
             AND LOWER(cv.utm_medium) = 'cpc' THEN 'Match'
        WHEN ch.name = 'Email'
             AND LOWER(cv.utm_source) = 'email'
             AND LOWER(cv.utm_medium) = 'email' THEN 'Match'
        WHEN ch.name = 'Facebook'
             AND LOWER(cv.utm_source) = 'facebook'
             AND LOWER(cv.utm_medium) = 'social' THEN 'Match'
        WHEN ch.name = 'Instagram'
             AND LOWER(cv.utm_source) = 'instagram'
             AND LOWER(cv.utm_medium) = 'social' THEN 'Match'
        WHEN ch.name = 'LinkedIn'
             AND LOWER(cv.utm_source) = 'linkedin'
             AND LOWER(cv.utm_medium) = 'display' THEN 'Match'
        WHEN ch.name = 'Organic'
             AND LOWER(cv.utm_source) = 'organic'
             AND LOWER(cv.utm_medium) = 'organic' THEN 'Match'
        ELSE 'Mismatch'
    END AS attribution_check
FROM marketing.conversions cv
JOIN marketing.campaigns c
    ON cv.campaign_id = c.id
JOIN marketing.channels ch
    ON c.channel_id = ch.id
WHERE cv.conversion_date BETWEEN DATE '2025-10-03'
                             AND DATE '2025-12-31'
  AND cv.funnel_stage = 'purchase'
GROUP BY
    ch.name,
    LOWER(cv.utm_source),
    LOWER(cv.utm_medium)
ORDER BY
    ch.name,
    purchase_events DESC;

-- M3: Evaluate spend, clicks and attributed purchase performance for individual campaigns.
-- Grain: One row per campaign across the analysis period.
-- Caveat: Purchase events are not unique customers; cost per purchase event is not CAC or proof of incremental acquisition.

WITH campaign_performance AS (
    SELECT
        c.id AS campaign_id,
        c.name AS campaign_name,
        c.status,
        ch.name AS channel,
        SUM(dm.spend) AS total_spend,
        SUM(dm.clicks) AS total_clicks
    FROM marketing.campaigns c
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    JOIN marketing.daily_metrics dm
        ON c.id = dm.campaign_id
    WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                             AND DATE '2025-12-31'
    GROUP BY
        c.id,
        c.name,
        c.status,
        ch.name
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
    cp.status,
    ROUND(cp.total_spend, 2) AS total_spend,
    cp.total_clicks,
    COALESCE(p.purchase_events, 0) AS purchase_events,
    ROUND(COALESCE(p.purchase_revenue, 0), 2) AS purchase_revenue,

    ROUND(
        COALESCE(p.purchase_revenue, 0)
        / NULLIF(cp.total_spend, 0),
        4
    ) AS attributed_roas,
    
CASE
    WHEN cp.total_spend = 0 THEN NULL
    ELSE ROUND(
        cp.total_spend
        / NULLIF(COALESCE(p.purchase_events, 0), 0),
        2
    )
END AS cost_per_purchase_event,

    ROUND(
        100.0 * COALESCE(p.purchase_events, 0)
        / NULLIF(cp.total_clicks, 0),
        4
    ) AS purchase_events_per_100_clicks

FROM campaign_performance cp
LEFT JOIN campaign_purchases p
    ON cp.campaign_id = p.campaign_id
ORDER BY
    attributed_roas DESC NULLS LAST,
    purchase_events DESC;

-- M3: Describe the spend distribution and purchase-event volume across paid campaigns.
-- Grain: One summary row across campaigns with positive recorded spend.
-- Caveat: Spend percentiles and purchase-event counts describe this dataset; they do not establish statistical significance or a universal screening threshold.

WITH campaign_spend AS (
    SELECT
        c.id AS campaign_id,
        ch.name AS channel,
        SUM(dm.spend) AS total_spend
    FROM marketing.campaigns c
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    JOIN marketing.daily_metrics dm
        ON c.id = dm.campaign_id
    WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                             AND DATE '2025-12-31'
    GROUP BY c.id, ch.name
),

campaign_purchases AS (
    SELECT
        campaign_id,
        COUNT(*) AS purchase_events
    FROM marketing.conversions
    WHERE conversion_date BETWEEN DATE '2025-10-03'
                              AND DATE '2025-12-31'
      AND funnel_stage = 'purchase'
    GROUP BY campaign_id
),

combined AS (
    SELECT
        cs.campaign_id,
        cs.channel,
        cs.total_spend,
        COALESCE(cp.purchase_events, 0) AS purchase_events
    FROM campaign_spend cs
    LEFT JOIN campaign_purchases cp
        ON cs.campaign_id = cp.campaign_id
    WHERE cs.total_spend > 0
)

SELECT
    COUNT(*) AS paid_campaigns,
    ROUND(MIN(total_spend), 2) AS min_spend,
    ROUND(PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY total_spend)::numeric, 2) AS spend_p25,
    ROUND(PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY total_spend)::numeric, 2) AS median_spend,
    ROUND(PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY total_spend)::numeric, 2) AS spend_p75,
    ROUND(MAX(total_spend), 2) AS max_spend,
    MIN(purchase_events) AS min_purchases,
    ROUND(AVG(purchase_events), 2) AS avg_purchases,
    MAX(purchase_events) AS max_purchases,
    COUNT(*) FILTER (WHERE purchase_events = 0) AS campaigns_with_zero_purchases,
    COUNT(*) FILTER (WHERE purchase_events BETWEEN 1 AND 2) AS campaigns_with_1_to_2_purchases,
    COUNT(*) FILTER (WHERE purchase_events BETWEEN 3 AND 4) AS campaigns_with_3_to_4_purchases,
    COUNT(*) FILTER (WHERE purchase_events >= 5) AS campaigns_with_5_or_more_purchases
FROM combined;

-- M3: Classify campaigns using minimum recorded-spend and purchase-event thresholds.
-- Grain: One summary row per evidence category across campaigns.
-- Caveat: The 5,000 spend and 3 purchase-event thresholds are operational screening rules, not statistical significance tests.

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
),

campaign_purchases AS (
    SELECT
        campaign_id,
        COUNT(*) AS purchase_events
    FROM marketing.conversions
    WHERE conversion_date BETWEEN DATE '2025-10-03'
                              AND DATE '2025-12-31'
      AND funnel_stage = 'purchase'
    GROUP BY campaign_id
),

classified AS (
    SELECT
        cs.*,
        COALESCE(cp.purchase_events, 0) AS purchase_events,
        CASE
            WHEN cs.total_spend = 0 THEN 'Organic - separate evaluation'
            WHEN cs.total_spend >= 5000
                 AND COALESCE(cp.purchase_events, 0) >= 3
                THEN 'Eligible for comparison'
            WHEN cs.total_spend >= 5000
                 AND COALESCE(cp.purchase_events, 0) <= 2
                THEN 'High-spend, low-outcome review'
            ELSE 'Insufficient evidence'
        END AS evidence_category
    FROM campaign_spend cs
    LEFT JOIN campaign_purchases cp
        ON cs.campaign_id = cp.campaign_id
)

SELECT
    evidence_category,
    COUNT(*) AS campaign_count,
    ROUND(SUM(total_spend), 2) AS total_spend,
    SUM(purchase_events) AS purchase_events
FROM classified
GROUP BY evidence_category
ORDER BY campaign_count DESC;

-- M3: Rank campaigns that meet the minimum spend and purchase-event requirements.
-- Grain: One row per eligible paid campaign.
-- Caveat: Ranking uses attributed purchase-event ROAS; it does not establish profitability or causal campaign impact.

WITH campaign_spend AS (
    SELECT
        c.id AS campaign_id,
        c.name AS campaign_name,
        c.status,
        ch.name AS channel,
        SUM(dm.spend) AS total_spend,
        SUM(dm.clicks) AS total_clicks
    FROM marketing.campaigns c
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    JOIN marketing.daily_metrics dm
        ON c.id = dm.campaign_id
    WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                             AND DATE '2025-12-31'
    GROUP BY c.id, c.name, c.status, ch.name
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

eligible AS (
    SELECT
        cs.*,
        cp.purchase_events,
        cp.purchase_revenue
    FROM campaign_spend cs
    JOIN campaign_purchases cp
        ON cs.campaign_id = cp.campaign_id
    WHERE cs.total_spend >= 5000
      AND cp.purchase_events >= 3
)

SELECT
    campaign_id,
    campaign_name,
    channel,
    status,
    ROUND(total_spend, 2) AS total_spend,
    purchase_events,
    ROUND(purchase_revenue, 2) AS purchase_revenue,
    ROUND(purchase_revenue / NULLIF(total_spend, 0), 4) AS attributed_roas,
    ROUND(total_spend / NULLIF(purchase_events, 0), 2)
        AS cost_per_purchase_event,
    ROUND(100.0 * purchase_events / NULLIF(total_clicks, 0), 4)
        AS purchase_events_per_100_clicks
FROM eligible
ORDER BY attributed_roas DESC;

-- M3: Identify campaigns with spend of at least 5,000 and no more than 2 purchase events.
-- Grain: One row per campaign meeting the high-spend, low-outcome criteria.
-- Caveat: Low purchase-event volume warrants investigation but does not, by itself, prove campaign failure.

WITH spend AS (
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
),

purchases AS (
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
    s.campaign_id,
    s.campaign_name,
    s.channel,
    ROUND(s.total_spend, 2) AS total_spend,
    COALESCE(p.purchase_events, 0) AS purchase_events,
    ROUND(COALESCE(p.purchase_revenue, 0), 2) AS purchase_revenue,
    ROUND(
        COALESCE(p.purchase_revenue, 0) / NULLIF(s.total_spend, 0),
        4
    ) AS attributed_roas
FROM spend s
LEFT JOIN purchases p
    ON s.campaign_id = p.campaign_id
WHERE s.total_spend >= 5000
  AND COALESCE(p.purchase_events, 0) <= 2
ORDER BY s.total_spend DESC;


-- M3: Compare conversions recorded in daily campaign metrics with attributed purchase-event counts.
-- Grain: One row per channel across the analysis period.
-- Caveat: The measures may use different event definitions and are not expected to reconcile automatically; the difference requires investigation.

WITH daily_totals AS (
    SELECT
        c.id AS campaign_id,
        ch.name AS channel,
        SUM(dm.conversions) AS daily_conversions
    FROM marketing.campaigns c
    JOIN marketing.channels ch
        ON c.channel_id = ch.id
    JOIN marketing.daily_metrics dm
        ON c.id = dm.campaign_id
    WHERE dm.metric_date BETWEEN DATE '2025-10-03'
                             AND DATE '2025-12-31'
    GROUP BY c.id, ch.name
),

purchase_totals AS (
    SELECT
        campaign_id,
        COUNT(*) AS purchase_events
    FROM marketing.conversions
    WHERE conversion_date BETWEEN DATE '2025-10-03'
                              AND DATE '2025-12-31'
      AND funnel_stage = 'purchase'
    GROUP BY campaign_id
)

SELECT
    d.channel,
    COUNT(*) AS campaigns,
    SUM(d.daily_conversions) AS daily_metric_conversions,
    SUM(COALESCE(p.purchase_events, 0)) AS purchase_events,
    SUM(d.daily_conversions)
        - SUM(COALESCE(p.purchase_events, 0)) AS difference
FROM daily_totals d
LEFT JOIN purchase_totals p
    ON d.campaign_id = p.campaign_id
GROUP BY d.channel
ORDER BY d.channel;