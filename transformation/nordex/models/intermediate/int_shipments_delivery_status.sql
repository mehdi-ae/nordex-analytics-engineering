with source as (
    select *
    from {{ ref('int_shipments_enriched') }}
),

with_status as (
    select
        *,
        case
            when is_delivered_without_date then 'to_investigate'
            when status = 'DELIVERED' and actual_delivery_date <= promised_delivery_date then 'on_time'
            when status = 'DELIVERED' and actual_delivery_date > promised_delivery_date then 'late'
            when status = 'IN_TRANSIT' then 'in_transit'
            else 'unknown_status'
        end as delivery_status
    from source
),

delivery_flags as (
    select
        *,
        -- A delivery is "measurable" when we can say on time vs late.
        delivery_status in ('on_time', 'late') as is_measurable_delivery,
        delivery_status = 'on_time' as is_on_time,
        delivery_status = 'late' as is_late
    from with_status
)

select *
from delivery_flags
