# M3 — Marketing Spend Efficiency Analysis

## 1. Objective and Scope

This analysis evaluates marketing channel and campaign efficiency for the 90-day reporting period from **2025-10-03 to 2025-12-31**, using the same inclusion rules established in M2. Actual spend is sourced from `daily_metrics.spend`, while purchase outcomes are sourced from event-level records where `funnel_stage = 'purchase'`.

The analysis uses campaign-linked, UTM-consistent purchase attribution as a last-touch proxy. UTM source and medium values were consistent with the corresponding campaign channels across all six channels.

## 2. Measurement Methodology

The primary efficiency measures are:

- **Attributed ROAS:** purchase-event revenue divided by campaign spend.
- **Cost per purchase event:** campaign spend divided by purchase-event count.
- **Purchase events per 100 clicks:** purchase-event count divided by clicks, multiplied by 100.

These are event-based measures, not unique-customer metrics. The available schema does not provide a customer identifier or chronological touch sequence to verify person-level last-touch attribution. Therefore, true customer acquisition cost (CAC), unique-customer conversion rate, and verified last-touch attribution cannot be calculated.

Daily aggregate revenue and conversion counts are retained as separate measures because their definitions could not be reconciled with purchase-event revenue and counts.

## 3. Channel Performance

Email was the strongest paid channel by attributed ROAS:

| Channel | Spend | Purchase Events | Purchase Revenue | ROAS |
|---|---:|---:|---:|---:|
| Email | 5,479.37 | 34 | 2,056.70 | 0.3754 |
| Facebook | 98,446.83 | 33 | 1,737.05 | 0.0176 |
| Google Ads | 243,947.18 | 34 | 2,566.11 | 0.0105 |
| Instagram | 75,197.32 | 14 | 469.13 | 0.0062 |
| LinkedIn | 195,880.09 | 3 | 92.93 | 0.0005 |

All paid channels recorded ROAS below 1.0. Email performed best relative to spend, but its recorded purchase revenue was still below its spend. Organic generated 24 purchase events and 1,338.85 in purchase revenue with zero recorded spend. Its ROAS and cost per purchase event are not applicable and should not be interpreted as zero-cost paid acquisition.

## 4. Campaign Screening and Ranking

To avoid misleading results from small samples, paid campaigns were screened using two operational thresholds:

- Minimum spend: **5,000**
- Minimum purchase events: **3**

The spend threshold is close to the 25th percentile of paid campaign spend (5,164.00). These are practical evidence-screening rules, not statistical significance tests.

Of 36 paid campaigns, 13 met both thresholds. The highest-ranked eligible campaign was **Win-Back Lapsed Users — Mar (Facebook)**, with 12,636.59 spend, 8 purchase events, 436.11 purchase revenue, and ROAS of 0.0345. No eligible campaign achieved ROAS above 1.0.

The apparent campaign winner, **New Audience — Email Feb**, recorded ROAS of 1.9373, but had only 212.30 spend. It does not meet the minimum-spend threshold and should be treated as insufficient evidence rather than a proven winner.

## 5. Underperformance and Investigation Priorities

LinkedIn is the clearest investigation priority. Its seven paid campaigns recorded 195,880.09 in spend but only three purchase events, representing 92.93 in purchase revenue and ROAS of approximately 0.0005.

This finding should be investigated alongside the M2 data-quality observation: LinkedIn campaigns recorded zero daily aggregate conversions despite event-level funnel activity. The discrepancy does not establish which measurement source is correct.

## 6. Limitations and Conclusion

Purchase events are not necessarily unique customers. UTM consistency does not prove chronological last-touch attribution. Daily aggregate conversions and purchase events differ substantially and should not be combined or treated as interchangeable. Recorded purchase-event revenue is also not assumed to represent all revenue attributable to campaigns.

**Conclusion:** Email is the strongest paid channel on the available event-based ROAS measure, but no paid channel or evidence-qualified campaign demonstrates positive revenue return above spend. LinkedIn warrants priority investigation, while low-spend apparent winners should not guide budget decisions without more evidence. Further decisions should follow validation of conversion and revenue definitions, attribution logic, and customer-level identifiers.