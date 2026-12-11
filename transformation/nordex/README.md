# NORDEX — dbt project

See the [project README](../../README.md) for the business context, architecture and data-quality decisions.

## Layers

| Folder | Materialisation | Role |
|---|---|---|
| `models/staging/` | view | One model per source table: cast, trim, deduplicate, flag contract violations |
| `models/intermediate/` | view | Joins and cross-table business rules |
| `models/marts/` | table | Star schemas: `fct_delivery_performance`, `fct_order_lines` and their dimensions |
| `tests/` | — | Singular tests (flag coherence, revenue reconciliation) |
| `analyses/` | — | Profiling queries used to write the data contracts |

## Commands

```bash
dbt deps                          # install dbt_utils
dbt build                         # all models + all tests
dbt build --select fct_order_lines+   # one model and everything downstream
dbt docs generate && dbt docs serve   # documentation and lineage graph
```

## Conventions

- Every model states its **grain** in its description and tests its primary key.
- Problems are **flagged** (`is_*` columns), not deleted.
- Unknown dimension members are explicit rows (`sku = 'UNKNOWN'`), never NULL foreign keys.
