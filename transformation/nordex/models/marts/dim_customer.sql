with customers as (
    select *
    from {{ ref('stg_customers') }}
),

final as (
    select
        customer_id,
        -- Display label for BI; the flag keeps the gap countable.
        coalesce(region, 'Unknown') as region,
        signup_date,
        is_region_missing,
        is_signup_missing
    from customers
)

select *
from final
