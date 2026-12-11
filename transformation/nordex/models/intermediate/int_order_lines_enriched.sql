with order_lines as (
    select *
    from {{ ref('stg_order_lines') }}
),

orders as (
    select *
    from {{ ref('stg_orders') }}
),

products as (
    select *
    from {{ ref('stg_products') }}
),

enriched as (
    select
        l.order_id,
        l.line_no,
        o.order_date,
        o.customer_id,
        o.ship_to_region,

        -- Orphan SKUs are routed to the unknown member of dim_product;
        -- the original value is kept for auditing.
        l.sku as source_sku,
        case when p.sku is null then 'UNKNOWN' else l.sku end as sku,
        p.sku is null as is_orphan_sku,

        l.quantity_ordered,
        l.unit_price_eur,
        p.list_price_eur,
        p.unit_cost_eur,

        -- Revenue = line_total_eur, not unit_price * quantity: on the 15 lines with a
        -- non-positive unit price, the total kept its correct value. Trust the plausible
        -- field, flag the broken one.
        l.line_total_eur as revenue_eur,
        l.quantity_ordered * p.list_price_eur - l.line_total_eur as discount_eur,
        l.quantity_ordered * p.unit_cost_eur as cogs_eur,

        l.is_price_non_positive,
        l.is_total_mismatch
    from order_lines l
    left join orders o
        on l.order_id = o.order_id
    left join products p
        on l.sku = p.sku
),

final as (
    select
        *,
        -- NULL for orphan SKUs (unknown cost): an honest "we don't know", not a fake 100% margin.
        revenue_eur - cogs_eur as gross_margin_eur
    from enriched
)

select *
from final
