# NORDEX — Analytics Engineering case study

**dbt · BigQuery · Python · GitHub Actions**

NORDEX is a fictional French online retailer that runs its own warehouses. Its data comes
from five operational systems that don't agree with each other: duplicated orders, products
that no longer exist, weights in the wrong unit, delivery dates that are missing for the
wrong reason, carrier names typed five different ways.

This project turns those sources into **tested, documented, reconciled models** that answer
two business questions:

- **Are we delivering on time?** By carrier, warehouse and region.
- **What do we sell, and at what margin?** By product, category, customer and day.

| | |
|---|---|
| Source systems | 5 (orders, warehouse, transport, finance, master data), 11 tables, 1.6M rows |
| dbt models | 21 (staging, intermediate, marts), 2 star schemas |
| Data tests | 114, run automatically on every pull request |
| Data issues found and handled | 13, each documented and guarded by a test |
| Revenue reconciled from source to mart | €132.7M, to the cent |

---

## Architecture

```mermaid
flowchart LR
    subgraph gen["Python generators"]
        A[5 source systems<br/>CSV files]
    end
    subgraph gcp["Google Cloud"]
        B[(GCS<br/>landing zone)] --> C[(BigQuery<br/>raw, all STRING)]
    end
    subgraph dbt["dbt"]
        D[staging<br/>cast · clean · flag] --> E[intermediate<br/>joins · business rules] --> F[marts<br/>star schemas]
    end
    A --> B
    C --> D
    F --> G[BI / analysts]
```

- **Raw layer loads everything as STRING.** Nothing is lost or silently cast on the way in;
  every type decision is made, visibly, in dbt staging with `SAFE_CAST`.
- **Staging** cleans one source table at a time and *flags* problems instead of deleting rows.
- **Intermediate** joins tables and applies cross-table business rules
  (e.g. "a shipment cannot leave before its order exists").
- **Marts** are Kimball star schemas, one row per business event, ready for BI.

## The two marts

```mermaid
flowchart LR
    subgraph delivery["Delivery performance"]
        FD[fct_delivery_performance<br/>1 row = 1 shipment]
        FD --- DC[dim_carrier]
        FD --- DS[dim_site]
    end
    subgraph sales["Sales"]
        FS[fct_order_lines<br/>1 row = 1 order line]
        FS --- DP[dim_product]
        FS --- DCU[dim_customer]
    end
    FD --- DD[dim_date]
    FS --- DD
```

**Delivery performance**: 174,875 shipments. Each one is classified `on_time`, `late`,
`in_transit` or `to_investigate`, with flags so an on-time rate only counts deliveries that
can actually be measured. *Result: 59.6% on time across 142,440 measurable deliveries.*

**Sales**: 436,696 order lines with revenue, discount, cost of goods and gross margin.
*Result: €132.7M revenue at 45.8% gross margin, Electronics leading at €55.4M.*

`dim_date` is shared by both marts (a conformed dimension), so delivery and sales can be
analysed on the same calendar.

---

## Data quality: what was wrong, and what was done about it

The sources contain realistic defects. Each one was **found by profiling**, **documented in a
data contract** ([docs/data_contracts/](docs/data_contracts/)) and **handled in the layer
where it can be seen**, with a test that fails if it comes back.

| Problem | Where | Rows | How it's handled | Guarded by |
|---|---|---|---|---|
| Orders sent twice by a source retry | orders, order_lines | 40 orders | Deduplicated in staging (latest version wins) | `unique` on the key |
| Carrier names in inconsistent case and spacing (`' CHRONOPOST'`, `'chronopost '`) | shipments | ~20% | Normalised (`UPPER(TRIM())`) on both sides of the join | `not_null` + `relationships` on `carrier_id` |
| "Delivered" with no delivery date (a bug), vs "in transit" with no date (normal) | shipments | 30 | Same NULL, opposite meaning: classified `to_investigate` vs `in_transit` | `accepted_values` + coherence test |
| Shipped before the order existed | shipments | 25 | Flagged `is_shipped_before_order`, excluded from KPIs | `not_null` on the flag |
| Missing destination region | shipments | 2,584 | Filled from the order, with `dest_region_source` for lineage | `accepted_values` on the source |
| Order lines for products not in the catalogue | order_lines | 60 | Routed to an `UNKNOWN` row of `dim_product`, original SKU kept | `relationships` to `dim_product` |
| Zero or negative unit price (line total still correct) | order_lines | 15 | Revenue taken from the line total; both fields flagged | `revenue_eur > 0` |
| Product weights recorded in kg instead of grams | products | 60 | Converted ×1000 (proven by a gap in the distribution), raw value + flag kept | `accepted_range` min 20 g |
| Customers missing a region or signup date | customers | ~3% | Shown as `'Unknown'`, flagged | `not_null` on the display column |
| Duplicate stock snapshots | inventory_snapshots | 20 | Deduplicated on the grain | `unique` combination |
| Finance dates as `DD/MM/YYYY` text | finance_ledger | all | Parsed in staging | — |
| Finance order key `11288` vs `ORD-011288` | finance_ledger | all | *Next: profitability mart* | — |
| Shipment weights computed from the kg products | shipments | 1,787 | *Next: recompute from order lines* | — |

**Principles used throughout:**
- **Flag, don't delete.** Suspicious rows stay countable and auditable; consumers decide.
- **An unknown member is a row, not a gap.** Joins never drop data, totals always add up,
  and the problem appears in reports as an explicit "Unknown" category.
- **Numbers are never invented.** Unknown costs stay NULL, so they can't fake a 100% margin.
- **Reconcile money end to end.** A test proves the sales mart holds exactly the revenue and
  line count of the source.

---

## Engineering practices

- **CI on every pull request** ([.github/workflows/dbt_ci.yml](.github/workflows/dbt_ci.yml)):
  `dbt build` runs every model and every test in a throwaway BigQuery dataset, which is
  deleted afterwards. A broken model or a failed test blocks the merge.
- **Every model states its grain** in its description and tests its primary key, so a join
  that multiplies rows is caught in the layer that causes it.
- **Data contracts** for every source table: expected schema, rules, known issues and decisions.
- **Git flow:** feature branches, pull requests into `develop`, `main` for releases.

## Repository layout

```
data_generation/    Python generators for the 5 source systems (see its README)
ingestion/          Upload CSVs to GCS, load them into BigQuery raw
transformation/     dbt project (staging / intermediate / marts, tests)
docs/               Data contracts, one per source table
.github/workflows/  CI
```

## Run it

Requires Python 3.13 and a Google Cloud project with BigQuery and a GCS bucket
(names are set at the top of the `ingestion/` scripts and in
[_sources.yml](transformation/nordex/models/staging/_sources.yml)).

```bash
pip install -r requirements.txt
gcloud auth application-default login

python data_generation/orchestrator.py   # 1. generate the 11 source CSVs
python ingestion/upload_to_gcs.py        # 2. upload to the landing bucket
python ingestion/load_to_bigquery.py     # 3. load into BigQuery raw

cd transformation/nordex
dbt deps
dbt build                                # 4. build all models and run all tests
dbt docs generate && dbt docs serve      # 5. browse the documentation and lineage
```

`dbt build` needs a `nordex` profile in `~/.dbt/profiles.yml` (BigQuery, `method: oauth`).

## Roadmap

- **Profitability mart:** reconcile finance with operations (does booked freight match shipped freight?).
- **Dashboard** on top of the marts.
- **Cost optimisation:** partitioned and incremental fact tables.
- **Orchestration** with Airflow.
