# Marketing Analytics

**Marketing Spend Audit, Efficiency Analysis & Budget Reallocation**

| Project Detail | Description |
|---|---|
| Author | Neharika Mandhan |
| Project Type | Data Analytics |
| Primary Tool | PostgreSQL |
| Other Tools | SQL, Python, Excel, Git, GitHub |
| Analysis Period | 03 October – 31 December 2025 |

## Project Overview

This project evaluates marketing expenditure and campaign performance using SQL-based analysis. It progresses from auditing marketing spend to measuring channel efficiency and developing a data-supported budget reallocation proposal.

The objective is to identify how marketing investment is distributed, evaluate the relative efficiency of paid channels, and recommend a more evidence-based allocation of the existing budget.

## Project Milestones

| Milestone | Focus | Deliverable |
|---|---|---|
| M1 | Project foundation and data exploration | SQL analysis and documentation |
| M2 | Marketing spend audit | `findings/02_audit.md` |
| M3 | Marketing efficiency analysis | `findings/03_efficiency.md` |
| M4 | Marketing budget reallocation | `findings/04_reallocation_proposal.md` |

Supporting SQL files are available in the `sql/` directory.

## M4: Marketing Budget Reallocation

M4 uses the M3 channel-performance findings to propose a reallocation of the existing 90-day budget envelope of **618,950.79 reported monetary units**.

The proposal reduces LinkedIn spending by 75,880.09, the largest channel reduction, and increases Facebook spending by 41,553.17, the largest channel addition. Email expansion is conditional on a staged pilot, while 58,950.79 remains unallocated as a central reserve.

Applying historical channel ROAS to the proposed channel budgets produces a planning scenario of approximately **136.5% higher attributed purchase revenue** than the historical paid-channel baseline. This is a scenario, not a guaranteed forecast; all five paid channels had historical ROAS below 1.

### Before-and-after visualisation

![Marketing Budget Reallocation: Before and After](spreadsheets/charts/before_after.png)

The first panel compares historical spend with proposed channel budgets. The second shows projected purchase revenue using historical channel ROAS.

### M4 Deliverables

- **[Reallocation Proposal](findings/04_reallocation_proposal.md):** Recommendation, budget changes, expected impact, risks, and measurement framework.
- **[Reallocation Workbook](spreadsheets/reallocation.xlsx):** Channel allocation, projected revenue, ROAS calculations, assumptions, and risk register.
- **[M4 SQL Analysis](sql/04_reallocation.sql):** Supporting channel, campaign, monthly ROAS, allocation, and Email pilot analysis.
- **[Workbook Generation Script](create_reallocation.py):** Python script used to generate the Excel workbook and chart.

## Reproducing M4 Outputs

The workbook and chart can be regenerated from the project root using Python.

1. Activate the project virtual environment:

   ```bash
   source .venv/bin/activate
   ```

2. Install the required packages if necessary:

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

The Excel workbook contains live formulas. Open it in a spreadsheet application that recalculates formulas before presenting or reviewing calculated values.

## Repository Structure

```text
Marketing-Analytics/
│
├── findings/
│   ├── 02_audit.md
│   ├── 03_efficiency.md
│   └── 04_reallocation_proposal.md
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

## Analytical Considerations

- Campaign-linked purchase revenue is an attribution proxy, not verified person-level last-touch revenue.
- Purchase events are not unique customers.
- Historical ROAS does not establish future performance or profitability.
- The proposed allocation and revenue estimates are planning scenarios subject to performance monitoring and validation.