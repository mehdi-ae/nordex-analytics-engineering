with products as (
    select *
    from {{ ref('stg_products') }}
),

known_products as (
    select
        sku,
        product_name,
        category,
        weight_grams,
        unit_cost_eur,
        list_price_eur,
        is_weight_corrected,
        false as is_unknown_member
    from products
),

-- Unknown member: order lines whose SKU is missing from the catalogue point here,
-- so joins never drop rows and revenue by category still adds up to the total.
-- Text gets a display label; numbers stay NULL so they cannot fake a cost or a margin.
unknown_member as (
    select
        'UNKNOWN' as sku,
        'Unknown product' as product_name,
        'Unknown' as category,
        cast(null as numeric) as weight_grams,
        cast(null as numeric) as unit_cost_eur,
        cast(null as numeric) as list_price_eur,
        false as is_weight_corrected,
        true as is_unknown_member
)

select * from known_products
union all
select * from unknown_member
