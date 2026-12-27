{#

How SCD Type 2 works

Scenario	                                    Expected behaviour

New customer	                                Insert a new record
Existing customer with changed data	            Expire old record and insert new record
Existing customer without changes	            No action
Deleted customer	                            Depends on snapshot configuration
Historical data	                                Maintained


#}

{{
    config(
        materialized='view',
        alias='customer_scd_type2_vw'
    )
}}

select
    customerid,
    customername,
    segment,
    country,
    state,
    dbt_valid_from as start_date,
    dbt_valid_to as end_date,
    case
        when dbt_valid_to is null then 'Y'
        else 'N'
    end as current_flag
from {{ ref('customer_scd_type2') }}