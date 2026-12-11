-- Reconciliation: the mart must not lose or create revenue on its way from staging.
-- Returns a row (= failure) if total revenue or line count differ.
with source_totals as (
    select count(*) as n_lines, sum(line_total_eur) as revenue
    from {{ ref('stg_order_lines') }}
),

mart_totals as (
    select count(*) as n_lines, sum(revenue_eur) as revenue
    from {{ ref('fct_order_lines') }}
)

select *
from source_totals s
cross join mart_totals m
where s.n_lines != m.n_lines
   or s.revenue != m.revenue
