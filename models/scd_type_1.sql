{#
In SCD Type 1:
- New customer → Insert.
- Existing customer with changed data → Update.
- Existing customer without changes → Updated by the default merge logic.
- Customer deleted from source → Retain the target record.
- Historical data → Not maintained.
#}



{{
    config(
        materialized='incremental',
        unique_key='customer_id',
        incremental_strategy='merge',
        merge_exclude_columns=['updated_at'],
        alias='customer_updates_tbl'
    )
}}


SELECT
    customerid AS customer_id,
    customername AS customer_name,
    segment,
    country,
    state,
    SYSDATE() AS updated_at
FROM {{ source('RAW_DATA', 'RAW_CUSTOMERS') }} src 

{% if is_incremental() %}

WHERE NOT EXISTS (
    SELECT 1
    FROM {{ this }} tgt
    WHERE tgt.customer_id = src.customerid
      AND EQUAL_NULL(tgt.customer_name, src.customername)
      AND EQUAL_NULL(tgt.segment, src.segment)
      AND EQUAL_NULL(tgt.country, src.country)
      AND EQUAL_NULL(tgt.state, src.state)
)

{% endif %}