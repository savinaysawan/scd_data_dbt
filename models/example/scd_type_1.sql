{{ 
    config(
    materialized='incremental', 
    unique_key='customerid', 
    incremental_strategy='merge',
    alias='customer_details_data_tbl'
    ) 
}}
select 
    customerid, 
    customername, 
    segment, 
    country,
    state,
    sysdate() as updated_at
from {{ source('RAW_DATA','RAW_CUSTOMERS') }} s

{% if is_incremental() %}

WHERE NOT EXISTS (
    SELECT 1
    FROM {{ this }} t
    WHERE t.customerid = s.customerid
)

{% endif %}