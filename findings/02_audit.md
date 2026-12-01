# M2 — Marketing Spend Audit

## 1. Executive Summary

This audit establishes a 90-day marketing spend baseline using the `marketing` PostgreSQL schema. The reporting period covers **3 October through 31 December 2025**, based on the latest available metric date of 31 December 2025.

Total recorded marketing spend during this period was **618,950.79** across **42 campaigns** with daily metric records. Google Ads and LinkedIn together accounted for **71.07%** of recorded spend, indicating a high concentration of investment in these two channels.

The audit also identified a significant discrepancy between daily aggregate conversion metrics and event-level conversion records for LinkedIn campaigns. This requires investigation before using the conversion metrics for channel-performance or return-on-investment decisions.

## 2. Channel Spend Distribution

| Channel | Campaigns | Spend | Share |
|---|---:|---:|---:|
| Google Ads | 9 | 243,947.18 | 39.42% |
| LinkedIn | 7 | 195,880.09 | 31.65% |
| Facebook | 8 | 98,446.83 | 15.90% |
| Instagram | 5 | 75,197.32 | 12.15% |
| Email | 7 | 5,479.37 | 0.89% |
| Organic | 6 | 0.00 | 0.00% |
| **Total** | **42** | **618,950.79** | **100.00%** |

Google Ads was the largest spending channel, followed by LinkedIn. Together, they represented over 71% of total recorded spend. Email accounted for less than 1%, while Organic had no recorded spend.

## 3. Monthly Spend Trend

Total monthly spend increased over the reporting period:

| Month | Spend | Average Daily Spend |
|---|---:|---:|
| October 2025 (3–31) | 190,748.26 | 6,577.53 |
| November 2025 | 205,604.04 | 6,853.47 |
| December 2025 | 222,598.49 | 7,180.60 |

Average daily spend increased by approximately **9.17%** between October and December. October covers only 29 days, so average daily spend is a more appropriate comparison than raw monthly totals.

## 4. Campaign-Level Findings

The ten highest-spending campaigns accounted for approximately **55.13%** of total spend. Five of the ten highest-spending campaigns belonged to LinkedIn.

All seven LinkedIn campaigns with recorded spend in the reporting period had zero conversions in `daily_metrics`. However, the event-level `conversions` table recorded nine conversion-stage events and three purchase-stage events across these campaigns.

This discrepancy indicates a potential tracking, aggregation, or reporting inconsistency. The two sources should not be treated as interchangeable until their definitions and processing logic are reconciled.

## 5. Data Quality Assessment

The following checks were completed:

- No duplicate `(campaign_id, metric_date)` records were found.
- All 90 calendar dates in the reporting period had at least one daily metric record.
- No negative or NULL spend values were found.
- All 488 zero-spend records belonged to the Organic channel.
- The campaign table contained 50 campaigns across five campaign types and three statuses: active, completed, and paused.
- No explicit test-campaign indicator was identified in the available schema.

Organic records were retained rather than excluded because zero spend is consistent with the channel's classification. Campaigns across all observed statuses were included because the audit measures historical recorded spend, not current campaign activity.

## 6. Scope and Limitations

The reporting cutoff was 2025-12-31, based on the latest available metric date. The 90-day reporting window runs from 2025-10-03 to 2025-12-31, inclusive. The start date is calculated as the reporting cutoff minus 89 days, giving exactly 90 calendar days.

Actual spend was sourced from `daily_metrics.spend`; campaign budgets were not used as a substitute for actual expenditure.

The available marketing schema does not contain identifiable refund or failed-payment fields, so no adjustments were made for these items. Currency is not specified in the schema and remains unverified.

Conversion-stage events and purchase-stage events were reported separately. Further reconciliation is required before establishing a definitive conversion measure or calculating reliable return on ad spend (ROAS).

## 7. Recommendations

1. Investigate the LinkedIn discrepancy between daily aggregate conversions and event-level conversion records.
2. Establish a single documented conversion definition for future reporting.
3. Verify the monetary unit and source-system currency.
4. Introduce an explicit test-campaign indicator if test campaigns exist.
5. Preserve channel, campaign, and date-level spend definitions for subsequent marketing-performance analysis.

**Conclusion:** The audit establishes a usable historical spend baseline, identifies channel concentration and increasing average daily spend, and highlights a conversion-data inconsistency that should be resolved before performance conclusions are drawn.


## Tables Examined

| Table | Grain | Purpose |
|---|---|---|
| `campaigns` | One row per campaign | Provides campaign names, channel associations, campaign types, start and end dates, planned budgets, and statuses. |
| `channels` | One row per channel | Provides the marketing channel names and channel classifications used to group campaigns. |
| `daily_metrics` | One row per campaign per metric date | Stores daily performance measures, including impressions, clicks, conversions, spend, and recorded revenue. |
| `conversions` | One row per conversion-funnel event | Stores event-level activity, including conversion dates, funnel stages, event values, and UTM attribution fields. |