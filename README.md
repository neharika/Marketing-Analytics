# Marketing Analytics

**Marketing Spend Audit, Efficiency Analysis, Budget Reallocation & Executive Decision Support**

> Most analytics projects stop at recommendations. This project goes further: it anticipates the objections a CMO, CFO, and Engineering team would raise before approving a marketing budget decision—and develops evidence-based responses.

## Project Overview

This project evaluates marketing expenditure and campaign performance using PostgreSQL, SQL, and Python. It progresses from auditing marketing spend to measuring channel efficiency, proposing a budget reallocation, and preparing for the executive discussion surrounding that decision.

The distinctive deliverable is the **M5 Pushback Memo**: a management-facing document that challenges the proposal from financial, strategic, technical, and organisational perspectives. It demonstrates how an analyst can acknowledge evidence limitations, defend recommendations, and identify the conditions under which a decision should change.

## Project Details

| Project Detail | Description |
|---|---|
| Author | Neharika Mandhan |
| Project Type | Marketing Analytics |
| Primary Tool | PostgreSQL |
| Other Tools | SQL, Python, Excel, Git, GitHub |
| Analysis Period | 3 October – 31 December 2025 |
| Total Recorded Spend | 618,950.79 reported monetary units |

## Featured Deliverable: The Pushback Memo

**[Read the M5 Pushback Memo](findings/05_pushback_memo.md)**

The memo anticipates six realistic stakeholder objections:

- **CFO:** Can historical ROAS scale with increased spending?
- **CFO:** Is the proposed Email investment justified by its limited evidence?
- **Engineering:** Is campaign attribution reliable enough to guide budget decisions?
- **CMO:** Does purchase-event ROAS undervalue LinkedIn's B2B contribution?
- **CFO:** Why reallocate when every paid channel has ROAS below 1?
- **CMO:** Why reduce established channels and retain an unallocated reserve?

Each response uses evidence from the earlier milestones, acknowledges genuine analytical limitations, and proposes practical management controls.

This is the project's central differentiator: analysis accompanied by preparation for the conversation in which the recommendation must be defended.

## Project Milestones

| Milestone | Focus | Deliverable |
|---|---|---|
| M1 | Project foundation and data exploration | SQL analysis and documentation |
| M2 | Marketing spend audit | [Spend Audit](findings/02_audit.md) |
| M3 | Marketing efficiency analysis | [Efficiency Analysis](findings/03_efficiency.md) |
| M4 | Marketing budget reallocation | [Reallocation Proposal](findings/04_reallocation_proposal.md) |
| M5 | Executive objections and decision support | [Pushback Memo](findings/05_pushback_memo.md) and [Executive Summary](findings/00_executive_summary.md) |

## M4: Marketing Budget Reallocation

M4 uses historical channel performance to propose reallocating the existing 90-day planning envelope of **618,950.79 reported monetary units**.

The proposal increases Facebook and Email allocations, reduces Google Ads, LinkedIn and Instagram allocations, and retains 58,950.79 as an unallocated central reserve.

Applying historical channel ROAS to proposed channel budgets produces an illustrative scenario of **16,371.10 in attributed purchase revenue**, compared with the historical paid-channel baseline of 6,921.92. This represents a 136.5% scenario increase, not a guaranteed forecast. All five paid channels recorded historical ROAS below 1.

### Before-and-after visualisation

![Marketing Budget Reallocation: Before and After](spreadsheets/charts/before_after.png)

The first panel compares historical spend with proposed channel budgets. The second shows projected purchase revenue using historical channel ROAS.

### M4 supporting deliverables

- [Reallocation Proposal](findings/04_reallocation_proposal.md) — Budget changes, rationale, scenario analysis, risks and measurement framework.
- [Reallocation Workbook](spreadsheets/reallocation.xlsx) — Channel allocation, projected revenue, ROAS calculations, assumptions and risks.
- [M4 SQL Analysis](sql/04_reallocation.sql) — Channel, campaign, monthly ROAS, allocation and Email pilot analysis.
- [Workbook Generation Script](create_reallocation.py) — Python script used to generate the workbook and chart.

## M5: Executive Decision Support

M5 takes the analysis beyond the recommendation itself.

The pushback memo addresses three important dimensions of executive decision-making:

1. **Financial accountability:** Distinguishing planning scenarios from forecasts and relative efficiency from profitability.
2. **Measurement credibility:** Acknowledging attribution limitations and identifying improvements needed before scaling investment.
3. **Organisational alignment:** Recognising channel-level strategic value, stakeholder concerns and the need for transparent reserve-release decisions.

The resulting recommendation is conditional: stage Email investment, improve tracking, evaluate LinkedIn using broader B2B measures, and release reserve funds only when supported by evidence.

## Reproducing M4 Outputs

The workbook and visualisation can be regenerated from the project root using Python.

1. Activate the virtual environment:

   ```bash
   source .venv/bin/activate
   ```

2. Install dependencies if necessary:

   ```bash
   python -m pip install openpyxl matplotlib
   ```

3. Run the generation script:

   ```bash
   python create_reallocation.py
   ```

The script generates:

- `spreadsheets/reallocation.xlsx`
- `spreadsheets/charts/before_after.png`

The workbook contains formulas. Open it in a spreadsheet application that recalculates formulas before reviewing calculated values.

## Repository Structure

```text
Marketing-Analytics/
│
├── findings/
│   ├── 00_executive_summary.md
│   ├── 02_audit.md
│   ├── 03_efficiency.md
│   ├── 04_reallocation_proposal.md
│   └── 05_pushback_memo.md
│
├── sql/
│   ├── 02_audit.sql
│   ├── 03_efficiency.sql
│   └── 04_reallocation.sql
│
├── spreadsheets/
│   ├── reallocation.xlsx
│   └── charts/
│       └── before_after.png
│
├── create_reallocation.py
└── README.md
```

## Analytical Considerations and Limitations

- Campaign-linked purchase revenue is an attribution proxy, not verified person-level last-touch revenue.
- Purchase events do not necessarily represent unique customers.
- Customer acquisition cost and causal incremental revenue cannot be reliably established from the available data.
- Historical ROAS does not guarantee future performance or establish profitability.
- The proposed allocation and revenue estimates are planning scenarios subject to monitoring and validation.
- Broader B2B pipeline contribution and some brand effects are not captured by purchase-event ROAS.

## Project Outcome

This project demonstrates an end-to-end analytical workflow: auditing data, writing SQL, evaluating marketing performance, modelling budget decisions, communicating uncertainty, and preparing defensible recommendations for executive stakeholders.