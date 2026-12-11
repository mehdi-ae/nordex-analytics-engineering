WITH source AS (
    SELECT * FROM {{ source('raw', 'products') }}
),

formatted AS (
    SELECT
        TRIM(sku) AS sku,
        TRIM(product_name) AS product_name,
        TRIM(category) AS category,
        SAFE_CAST(weight_grams AS NUMERIC) AS weight_grams_raw,
        SAFE_CAST(unit_cost_eur AS NUMERIC) AS unit_cost_eur,
        SAFE_CAST(list_price_eur AS NUMERIC) AS list_price_eur
    FROM source
),

unit_fixed AS (
    SELECT
        *,
        -- Unit drift: ~4% of weights were recorded in kg. No real product weighs
        -- under 20 g (catalogue minimum is 50 g), so < 20 means kg -> convert.
        weight_grams_raw < 20 AS is_weight_corrected,
        CASE
            WHEN weight_grams_raw < 20 THEN weight_grams_raw * 1000
            ELSE weight_grams_raw
        END AS weight_grams
    FROM formatted
),

contract_flags AS (
    SELECT
        sku,
        product_name,
        category,
        weight_grams,
        weight_grams_raw,
        unit_cost_eur,
        list_price_eur,
        is_weight_corrected,
        -- Checked on the corrected weight: catches anomalies the kg fix does not explain.
        weight_grams < 20 OR weight_grams > 20000 AS is_weight_out_of_bounds,
        list_price_eur < unit_cost_eur AS is_price_below_cost,
        weight_grams <= 0 OR unit_cost_eur <= 0 OR list_price_eur <= 0 AS has_non_positive_value,
        weight_grams IS NULL AS is_weight_uncastable
    FROM unit_fixed
)

SELECT *
FROM contract_flags
