from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment
from openpyxl.utils import get_column_letter
from openpyxl.worksheet.dimensions import ColumnDimension
from pathlib import Path
import matplotlib.pyplot as plt

# Create workbook
wb = Workbook()

# Rename the default worksheet
ws = wb.active
ws.title = "Channel Allocation"

# Worksheet title
ws["A1"] = "Marketing Budget Reallocation Proposal"
ws["A1"].font = Font(size=16, bold=True)

ws["A2"] = "Historical period: 03 Oct 2025 – 31 Dec 2025"
ws["A3"] = "Proposed period: Next 90-day quarter (planning scenario)"
ws["A2"].font = Font(italic=True)
ws["A3"].font = Font(italic=True)

# Column headers
headers = [
    "Channel",
    "Current Spend",
    "Historical ROAS",
    "Historical Revenue",
    "Proposed Budget",
    "Budget Change",
    "Projected Revenue",
    "Projected ROAS"
]

for col_num, header in enumerate(headers, start=1):
    cell = ws.cell(row=5, column=col_num, value=header)
    cell.font = Font(bold=True, color="FFFFFF")
    cell.fill = PatternFill("solid", fgColor="1F4E78")
    cell.alignment = Alignment(horizontal="center", wrap_text=True)

# Historical and proposed allocation inputs
data = [
    ["Email", 5479.37, 0.3754, 2056.70, 30000.00],
    ["Facebook", 98446.83, 0.0176, 1737.05, 140000.00],
    ["Google Ads", 243947.18, 0.0105, 2566.11, 210000.00],
    ["Instagram", 75197.32, 0.0062, 469.13, 60000.00],
    ["LinkedIn", 195880.09, 0.0005, 92.93, 120000.00],
    ["Unallocated Reserve", 0.00, None, 0.00, 58950.79],
]

for row_num, row_data in enumerate(data, start=6):
    for col_num, value in enumerate(row_data, start=1):
        ws.cell(row=row_num, column=col_num, value=value)

    # Budget change = proposed budget - current spend
    ws.cell(row=row_num, column=6, value=f"=E{row_num}-B{row_num}")

    # Projected revenue = proposed budget × historical ROAS
    if row_data[0] != "Unallocated Reserve":
        ws.cell(row=row_num, column=7, value=f"=E{row_num}*D{row_num}/B{row_num}")
        ws.cell(row=row_num, column=8, value=f"=G{row_num}/E{row_num}")

# Total row
total_row = 12
ws.cell(total_row, 1, "TOTAL")

for col in [2, 4, 5, 6, 7]:
    letter = get_column_letter(col)
    ws.cell(total_row, col, f"=SUM({letter}6:{letter}11)")
# Blended historical ROAS
ws["C12"] = "=D12/B12"

# Blended projected ROAS (exclude unallocated reserve)
ws["H12"] = "=G12/SUM(E6:E10)"
# Formatting
for row in ws.iter_rows(min_row=6, max_row=12, min_col=2, max_col=8):
    for cell in row:
        cell.number_format = '#,##0.00'

for row in range(6, 11):
    ws.cell(row, 3).number_format = "0.0000"
# Format blended historical ROAS
ws["C12"].number_format = "0.0000"

for row in range(6, 13):
    ws.cell(row, 8).number_format = "0.0000"

for cell in ws[12]:
    cell.font = Font(bold=True)
    cell.fill = PatternFill("solid", fgColor="D9EAF7")

# Column widths
widths = {
    "A": 24,
    "B": 18,
    "C": 18,
    "D": 20,
    "E": 20,
    "F": 18,
    "G": 20,
    "H": 18
}

for column, width in widths.items():
    ws.column_dimensions[column].width = width

ws.freeze_panes = "B6"
ws.auto_filter.ref = "A5:G11"

# Sheet 2: Assumptions & Risks
ws2 = wb.create_sheet("Assumptions & Risks")

headers = [
    "Category",
    "Assumption / Risk",
    "Explanation",
    "Impact",
    "Mitigation"
]

ws2.append(headers)

assumptions = [
    [
        "Planning",
        "90-day planning period",
        "The proposed allocation uses the same 90-day period as the M3 analysis.",
        "Makes historical and proposed budgets comparable.",
        "Review actual performance at the end of the quarter."
    ],
    [
        "Budget",
        "Fixed budget envelope",
        "The proposed total remains 618950.79 reported monetary units.",
        "Prevents the proposal from increasing the overall budget.",
        "Reconcile actual spend against the approved budget."
    ],
    [
        "Forecast",
        "Historical ROAS remains constant",
        "Projected revenue applies each channel's historical M3 ROAS to its proposed budget.",
        "Actual returns may differ because of saturation, seasonality, and execution.",
        "Treat projections as planning scenarios, not guaranteed outcomes."
    ],
    [
        "Attribution",
        "Purchase-event revenue is a proxy",
        "Revenue is based on campaign-linked purchase events using UTM-consistent attribution.",
        "It may not represent all revenue or true person-level last-touch attribution.",
        "Improve tracking and validate attribution before making larger commitments."
    ],
    [
        "Reserve",
        "Reserve remains unallocated",
        "The 58950.79 reserve is not assigned to any channel and is excluded from projected ROAS.",
        "The full budget is preserved without forcing additional spend.",
        "Release reserve only after a separate performance review."
    ],
    [
        "Email",
        "Email expansion is conditional",
        "The proposed 30000 Email allocation is staged, beginning with a 5000 four-week pilot.",
        "Email's historical ROAS is based on a relatively small purchase-event sample.",
        "Release further tranches only after reviewing ROAS, event volume, and tracking quality."
    ]
]

channel_risks = [
    # Email expansion
    ["Risk - Email", "Small historical sample",
     "Email generated only 34 purchase events during the 90-day M3 period.",
     "The historical ROAS of 0.3754 may not remain stable at a larger budget.",
     "Use the initial 5000 four-week pilot and review purchase volume and ROAS."],
    ["Risk - Email", "Scaling may reduce efficiency",
     "The proposed 30000 allocation is approximately 5.5 times historical Email spend.",
     "Higher spend may not produce proportional revenue.",
     "Release the remaining budget in conditional stages rather than upfront."],
    ["Risk - Email", "Tracking limitations",
     "The available data does not include email delivery, bounce, open, or unsubscribe metrics.",
     "Engagement and list-quality problems may go undetected.",
     "Validate UTM tracking and monitor available traffic and conversion-quality metrics."],

    # Facebook expansion
    ["Risk - Facebook", "Diminishing returns",
     "Facebook budget increases by 42.21%, from 98446.83 to 140000.",
     "Additional spend may reach less responsive audiences and lower ROAS.",
     "Prioritise stronger campaign types and review performance regularly."],
    ["Risk - Facebook", "Seasonality",
     "Black Friday generated a campaign ROAS of 0.0628, but this result came from a seasonal campaign.",
     "Seasonal performance may not repeat during a normal quarter.",
     "Do not apply the Black Friday result to the entire proposed budget."],
    ["Risk - Facebook", "Campaign concentration",
     "Win-Back and Re-engage campaigns performed better than some other Facebook campaigns.",
     "Over-reliance on a small set of campaign types could limit growth.",
     "Monitor performance by campaign rather than relying only on channel averages."],

    # LinkedIn reduction
    ["Risk - LinkedIn", "Delayed B2B conversions",
     "LinkedIn recorded only 3 purchase events during M3.",
     "Longer B2B sales cycles may mean some value is not visible in the reporting window.",
     "Retain a 120000 allocation and review longer-term lead outcomes when available."],
    ["Risk - LinkedIn", "Incomplete attribution",
     "The analysis uses campaign-linked purchase events rather than person-level attribution.",
     "LinkedIn's contribution to assisted conversions may be understated.",
     "Improve attribution and evaluate available lead-quality indicators."],
    ["Risk - LinkedIn", "Reduced audience reach",
     "The proposed budget reduces LinkedIn spend by 38.74%.",
     "A substantial reduction could affect brand visibility and prospect reach.",
     "Monitor reach and qualified lead indicators before considering further cuts."],

    # Google Ads reduction
    ["Risk - Google Ads", "Loss of stronger campaign volume",
     "Some Google campaigns recorded ROAS above the channel average, including Win-Back Lapsed Users Feb at 0.0344.",
     "A broad reduction could constrain campaigns with relatively stronger results.",
     "Protect stronger campaign types when managing the reduced budget."],
    ["Risk - Google Ads", "Small campaign samples",
     "Campaign-level purchase-event counts are relatively low.",
     "Individual ROAS results may be volatile and may not predict future performance.",
     "Review campaign results over a longer period before making further cuts."],
    ["Risk - Google Ads", "Reduced search visibility",
     "The proposed budget decreases Google Ads spend by 33947.18.",
     "Lower spend could reduce impressions, clicks, or traffic from relevant searches.",
     "Monitor traffic and campaign performance after the reduction."],

    # Instagram reduction
    ["Risk - Instagram", "Loss of stronger campaign opportunities",
     "Back to School recorded a campaign ROAS of 0.0128, above Instagram's overall ROAS of 0.0062.",
     "A general reduction could constrain relatively stronger campaigns.",
     "Prioritise stronger campaign types within the 60000 allocation."],
    ["Risk - Instagram", "Seasonal variation",
     "Instagram's monthly ROAS declined from 0.0096 in November to 0.0027 in December.",
     "The decline may reflect timing or campaign mix rather than a permanent channel weakness.",
     "Continue monthly monitoring before considering further reductions."],
    ["Risk - Instagram", "Small purchase-event volume",
     "Instagram recorded 14 purchase events during M3.",
     "The limited volume makes campaign-level comparisons less reliable.",
     "Evaluate results over the full quarter and avoid decisions based on isolated events."]
]

assumptions.extend(channel_risks)


for row in assumptions:
    ws2.append(row)

# Format Sheet 2
column_widths = {
    "A": 20,
    "B": 30,
    "C": 55,
    "D": 45,
    "E": 55
}

for column, width in column_widths.items():
    ws2.column_dimensions[column].width = width

# Wrap text and align cells
for row in ws2.iter_rows(min_row=2):
    for cell in row:
        cell.alignment = Alignment(
            wrap_text=True,
            vertical="top"
        )

# Highlight category labels
for row in range(2, ws2.max_row + 1):
    ws2.cell(row=row, column=1).font = Font(bold=True)

ws2.sheet_view.showGridLines = False


# Format the header row
for cell in ws2[1]:
    cell.font = Font(bold=True, color="FFFFFF")
    cell.fill = PatternFill(
        start_color="1F4E78",
        end_color="1F4E78",
        fill_type="solid"
    )

ws2.freeze_panes = "A2"
ws2.auto_filter.ref = ws2.dimensions

# Save workbook
output_path = Path("spreadsheets/reallocation.xlsx")
wb.save(output_path)


# Generate before/after budget and projected revenue chart
chart_data = [row for row in data if row[0] != "Unallocated Reserve"]

channels = [row[0] for row in chart_data]
current_spend = [row[1] for row in chart_data]
proposed_budget = [row[4] for row in chart_data]

# Calculate projected revenue using historical revenue and spend
projected_revenue = [
    row[4] * row[3] / row[1]
    for row in chart_data
]

# Create two-panel visualisation
fig, (ax1, ax2) = plt.subplots(
    1, 2,
    figsize=(14, 6)
)

x = list(range(len(channels)))
width = 0.35

# Panel 1: Current vs proposed budget
ax1.bar(
    [i - width / 2 for i in x],
    current_spend,
    width,
    label="Current Spend"
)

ax1.bar(
    [i + width / 2 for i in x],
    proposed_budget,
    width,
    label="Proposed Budget"
)

ax1.set_title("Budget Allocation: Before vs After")
ax1.set_xlabel("Marketing Channel")
ax1.set_ylabel("Reported Monetary Units")
ax1.set_xticks(x)
ax1.set_xticklabels(channels, rotation=15)
ax1.legend()
ax1.grid(axis="y", alpha=0.3)

# Panel 2: Projected purchase revenue
ax2.bar(
    channels,
    projected_revenue,
    label="Projected Revenue"
)

ax2.set_title("Projected Purchase Revenue by Channel")
ax2.set_xlabel("Marketing Channel")
ax2.set_ylabel("Reported Monetary Units")
ax2.tick_params(axis="x", rotation=15)
ax2.legend()
ax2.grid(axis="y", alpha=0.3)

# Main title
fig.suptitle(
    "Marketing Budget Reallocation: Before and After",
    fontsize=15,
    fontweight="bold"
)

fig.tight_layout()

# Save chart
chart_path = Path("spreadsheets/charts/before_after.png")
chart_path.parent.mkdir(parents=True, exist_ok=True)

plt.savefig(chart_path, dpi=300, bbox_inches="tight")
plt.close()

print(f"Chart created: {chart_path}")


print(f"Workbook created: {output_path}")