WITH source AS (
    SELECT *
    FROM {{ source('raw', 'sites') }}
),
final AS (
    SELECT
        TRIM(site_id) AS site_id,
        TRIM(city) AS city,
        TRIM(region) AS region,
        SAFE_CAST(storage_capacity_units AS NUMERIC) AS storage_capacity_units
    FROM source
)

SELECT *
FROM final
