-- A measurable delivery must be exactly one of on_time / late;
-- a non-measurable one must be neither. Returns the rows that break this.
select *
from {{ ref('fct_delivery_performance') }}
where (is_measurable_delivery and (is_on_time = is_late))
   or (not is_measurable_delivery and (is_on_time or is_late))
