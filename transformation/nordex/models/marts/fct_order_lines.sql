with order_lines as (
    select *
    from {{ ref('int_order_lines_enriched') }}
),

final as (
    select
        {{ dbt_utils.generate_surrogate_key(['order_id', 'line_no']) }} as order_line_key,
        order_id,
        line_no,
        order_date,
        customer_id,
        sku,
        source_sku,
        ship_to_region,
        quantity_ordered,
        unit_price_eur,
        list_price_eur,
        revenue_eur,
        discount_eur,
        cogs_eur,
        gross_margin_eur,
        is_orphan_sku,
        is_price_non_positive,
        is_total_mismatch
    from order_lines
)

select *
from final
