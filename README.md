# Retail Sales Dashboard — SQL warehouse + Power BI

**An end-to-end retail analytics project.** Messy source exports become a tested SQL star schema, then SQL reporting marts, then a Power BI report and a live interactive web dashboard. Leadership can use it to monitor revenue, profitability, store performance and customer purchasing patterns.

`SQL (PostgreSQL · DuckDB)` · `Power BI (DAX · Power Query · RLS)` · `Python (orchestration)` · `Dimensional modelling` · `Data quality testing`

![Overview page](docs/img/overview.png)

> **Business:** *Marigold & Co.* is a fictional Indian omnichannel lifestyle retailer: 20 stores in 4 regions plus an online store. The data runs from April 2023 to October 2026 (FY24 → FY27 YTD), with **567K order lines**, **300K orders** and **68K customers**, all in ₹ and using the April–March fiscal year. The data is synthetic but realistic, and it has business stories planted in it for the analysis to find (see below).

---

## Business questions it answers

| Question | Where | Finding (FY26 / FY27 YTD) |
|---|---|---|
| Are we growing, and where? | Overview | Revenue is **+9.4% YoY** (FY27 YTD vs the same months of FY26). Online is **+23%** while stores are **+5%**, and online is now **27%** of sales |
| Why is margin slipping? | Profitability | Gross margin fell **1.2 pp**. The discount rate rose from **5.1% to 8.7%**, driven by the *Mega Summer Sale* |
| Do promotions pay off? | Profitability | The usual 30% end-of-season sale adds **+31%** incremental revenue for **−23%** gross profit. The 45% *Mega Summer Sale* added the same **+34%** revenue for **−68%** profit, so the deeper discount bought no extra sales |
| Which categories are a margin drag? | Overview, Profitability | Electronics Accessories is **20%** of revenue but only **7%** of gross profit (14% margin). Apparel and Beauty are the profit engines |
| Which stores are off plan? | Stores | 11 of 20 stores are below the FY27 YTD target. Lucknow missed target **13 months in a row** after a competitor opened (FY26 **−21%**), and has since been re-planned |
| Where do returns hurt? | Products | **25%** of footwear bought online comes back, vs **5%** in store. 71% of those returns are size/fit, which points to a size-guide and fit-tool fix |
| Who are our best customers? | Customers | The top 20% of customers bring in **57%** of revenue. *Champions* are 17% of customers and **41%** of revenue. *Can't Lose Them* holds 15% of revenue at risk |
| What sells together? | Products | Phone case → screen protector (**4.4× lift**) and cookware → kitchen tools (**4.5×**) are bundle and cross-merchandising candidates |
| How are customers paying? | Customers | **UPI** went from 42% to 60% of orders. Cash is fading |

Each of these findings comes from a SQL query in [`sql/analysis/`](sql/analysis); see the [results](sql/analysis/RESULTS.md).

## Architecture

```mermaid
flowchart LR
    S[8 source CSV exports<br/>POS · e-commerce · ERP] -->|COPY| R[(raw schema<br/>landing, all text)]
    R -->|03_transform.sql| W[(dw schema<br/>star schema)]
    W -->|04_data_quality.sql| Q{17 DQ checks<br/>gate}
    Q -->|pass| M[(mart schema<br/>17 reporting views,<br/>materialised)]
    Q -.->|fail| X[refresh stops<br/>audit.dq_results]
    M --> P[Power BI<br/>CSV / PostgreSQL import]
    M --> D[Web dashboard<br/>self-contained HTML]
    M --> A[sql/analysis<br/>12 business questions]
```

The same SQL runs unchanged on **PostgreSQL 16**, where Power BI connects natively, and on **DuckDB**, a zero-setup local file. A test checks that both engines return identical marts.

### Star schema (`dw`)

| Table | Grain | Rows | Notes |
|---|---|---:|---|
| `fact_sales` | order line | 567,302 | gross, discount, net, COGS, gross profit |
| `fact_returns` | return line | 28,376 | linked to the sale line; dated by sale date (active) and return date (inactive) |
| `fact_store_target` | store × month | 887 | revenue plan, phased by festival calendar |
| `dim_date` | day | 1,461 | Indian fiscal calendar (Apr–Mar), fiscal periods, Diwali windows |
| `dim_store` | store | 21 | region, channel, format, sq ft |
| `dim_product` | SKU | 400 | category, subcategory, cost, price band |
| `dim_customer` | customer | 68,001 | loyalty tier, age band, home region. Key 0 = guest |
| `dim_promotion` | promotion | 15 | depth, scope, dates. Key 0 = none |

## What's in the SQL

| File | Highlights |
|---|---|
| [`01_raw.sql`](sql/01_raw.sql) | Landing zone. Everything loads as text, so no row is lost to a type error |
| [`02_dw_schema.sql`](sql/02_dw_schema.sql) | Kimball star schema with PK/FK constraints and unknown members |
| [`03_transform.sql`](sql/03_transform.sql) | Fiscal calendar via `generate_series`, de-duplication, canonical category spelling (window function over spelling variants), whitespace normalisation, surrogate keys |
| [`04_data_quality.sql`](sql/04_data_quality.sql) | 17 assertions (uniqueness, referential integrity, reconciliation to source, business rules) plus a cleaning-summary view |
| [`05_marts.sql`](sql/05_marts.sql) | `GROUPING SETS` for exact distinct counts per filter combination, `LAG`/`RANK` scorecards, like-for-like YTD, NTILE-based **RFM**, quarterly **cohort retention**, **market-basket** lift (self-join), **difference-in-differences** promotion uplift, Pareto |
| [`analysis/`](sql/analysis) | 12 business questions, including a **gaps-and-islands** query for consecutive missed-target months |

## Power BI kit

You can't commit a `.pbix` file meaningfully to Git, so [`powerbi/`](powerbi) contains everything needed to build the report in about 90 minutes, documented step by step:

- **[BUILD_GUIDE.md](powerbi/BUILD_GUIDE.md)** — the model, relationships, 6 report pages visual by visual, bookmarks, drill-through, tooltip pages, **row-level security** and publishing
- **[measures.dax](powerbi/measures.dax)** — **61 DAX measures**: fiscal-year time intelligence with a guard against partial years, `USERELATIONSHIP` on returns, new/repeat customers, target attainment, Pareto, RANKX and a metric switcher
- **[measures_query_view.dax](powerbi/measures_query_view.dax)** — the same measures as one `DEFINE` block, so you can add all of them in a single step
- **[power_query/](powerbi/power_query)** — typed M scripts for CSV or PostgreSQL sources
- **[theme.json](powerbi/theme.json)** — a report theme matching the web dashboard
- **[EXPECTED_VALUES.md](powerbi/EXPECTED_VALUES.md)** — SQL-computed totals that every visual must reconcile to

## Quickstart

```bash
pip install -r requirements.txt
python -m retailbi all                 # generate → build warehouse → DQ gate → marts → publish (~20 s, DuckDB)
open dashboard/index.html
```

With PostgreSQL:
```bash
createdb retail
python -m retailbi all --engine postgres --dsn postgresql://user:pass@localhost/retail
```

| Command | Does |
|---|---|
| `python -m retailbi generate` | Writes the 8 source exports to `data/raw/` |
| `python -m retailbi build` | raw → dw → DQ gate → marts, logged in `audit.*` |
| `python -m retailbi publish` | Power BI CSVs, DAX query file, analysis results, expected values, dashboard |
| `make test` | Test suite. Set `RETAIL_PG_DSN` to include the PostgreSQL parity test |

## Dashboard tour

The web dashboard is one HTML file with no server and no external dependencies. It has 6 pages, and three slicers (fiscal year, region, channel) scope every visual. It includes like-for-like YoY comparisons, a table view for every chart, light/dark themes, keyboard focus, and it works on mobile.

| | |
|---|---|
| **Overview** — KPI cards vs prior year and target, monthly revenue vs PY vs target, auto-generated insights, region growth, category revenue-vs-profit share | ![](docs/img/overview.png) |
| **Profitability** — gross-sales-to-profit waterfall, monthly margin vs PY, expandable category matrix, discount depth vs margin, promotion payback (difference-in-differences) | ![](docs/img/profit.png) |
| **Stores** — sortable scorecard with attainment status, growth-vs-attainment bubble chart, monthly attainment heatmap | ![](docs/img/stores.png) |
| **Customers** — new/repeat KPIs, RFM segments with a CRM playbook, cohort retention, Pareto curve, payment mix | ![](docs/img/customers.png) |
| **Products & returns** — top 10 by revenue or profit, return rate by channel, basket affinity, delisting candidates | ![](docs/img/products.png) |
| **Data health** — refresh workflow, 17 DQ checks, ETL fixes, refresh log, star schema | ![](docs/img/data.png) |

<details><summary>Dark mode</summary>

![](docs/img/overview-dark.png)
![](docs/img/stores-dark.png)
</details>

**Publish it:** push to GitHub and enable Pages, then open `/dashboard/`.

## Data quality and testing

- **17 SQL data-quality checks** run on every refresh, and any `error` failure stops the build. Results are written to `audit.dq_results`, and each refresh is logged in `audit.etl_run_log`.
- The ETL fixes the source mess and reports what it fixed: 2,269 duplicate export rows, 40 void lines, 27 mis-spelled categories, 2,982 lower-case store codes, 163K guest orders mapped to a guest key.
- **pytest** (9 tests) covers:
  - a clean refresh;
  - the DQ gate *rejecting a corrupted export*;
  - revenue reconciling with an independent pandas calculation from the raw files;
  - GROUPING SETS consistency and window-function correctness;
  - the planted business stories being found;
  - all 12 analysis queries running;
  - **PostgreSQL and DuckDB returning identical marts**.

## Project structure

```
retail-sales-analytics/
├── sql/                     # the heart of the project — runs on PostgreSQL and DuckDB
│   ├── 01_raw.sql  02_dw_schema.sql  03_transform.sql  04_data_quality.sql  05_marts.sql
│   └── analysis/            # 12 business-question queries + RESULTS.md
├── powerbi/                 # BUILD_GUIDE, 61 DAX measures, Power Query, theme, expected values
├── dashboard/               # template.html (source) → index.html (built, data embedded)
├── retailbi/                # Python: data generator, refresh orchestration, exports, CLI
├── data/raw/                # source exports (regenerated)
├── data/exports/            # Power BI import files + dashboard JSON
├── tests/                   # pytest suite
└── docs/                    # case study + resume kit, screenshots
```

## Limitations

- The data is **synthetic**. It is realistic in shape and planted with known stories so the analysis can be validated. The SQL, model and report work unchanged on a real POS export with the same columns.
- Targets are monthly, so attainment is exact at month level and above; day-level slicing shows full-month targets.
- RFM, cohorts, basket and Pareto are pre-computed over the full history and are intentionally not filtered by the slicers.

## License

MIT. Marigold & Co., its stores, brands and customers are fictional.
