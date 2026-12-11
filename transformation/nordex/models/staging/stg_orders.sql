WITH source AS (
    SELECT *
    FROM {{ source('raw', 'orders') }}
),
formatted AS (
    SELECT
        TRIM(order_id) AS order_id,
        TRIM(customer_id) AS customer_id,
        SAFE_CAST(order_ts AS TIMESTAMP) AS order_ts,
        SAFE_CAST(order_date AS DATE) AS order_date,
        TRIM(ship_to_region) AS ship_to_region,
        TRIM(status) AS status
    FROM source
),
final AS (
    SELECT
        order_id,
        customer_id,
        order_ts,
        order_date,
        ship_to_region,
        status,
        ship_to_region IS NULL AS is_region_missing
    FROM formatted
    -- One row per order_id: partition on the business key only, so that a
    -- duplicate whose columns differ is still removed (latest version wins).
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY order_id
        ORDER BY order_ts DESC
    ) = 1
)

SELECT *
FROM final
