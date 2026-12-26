### Defination 

Type 0 (Retain Original): Keeps the initial value fixed and ignores updates—good for immutable attributes like birthdates or original registration details.

Keep the first observed customer record unchanged.

New customers are inserted; changes to existing customers are ignored. A full refresh rebuilds from current source, so it cannot preserve original values.

### Source RAW Data

SELECT * FROM TRANSFORM_DB.RAW_SCH.RAW_CUSTOMERS;

CUSTOMERID	CUSTOMERNAME	SEGMENT	COUNTRY	STATE
AA-10315	Alex Avila	Consumer	    United States	Texas
AA-10375	Allen Armold	Consumer	United States	Tennessee
AA-10480	Andrew Allen	Consumer	United States	North Carolina
AA-10645	Anna Andreadi	Consumer	United States	Pennsylvania
AB-10015	Aaron Bergman	Consumer	United States	Washington
AB-10060	Adam Bellavance	Home Office	United States	Washington

### Based on this table is created using below.

Keep the first observed customer record unchanged. Save as `models/scd_type_zero.sql`.

```sql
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

```

New customers are inserted; changes to existing customers are ignored. A full refresh rebuilds from current source, so it cannot preserve original values.


### Understanding the incremental condition
This condition becomes true when:
- The target table already exists.
- The model is configured as incremental.
- The model is not running in full-refresh mode.

This is the most important part of your SCD Type 0 implementation.
- {{ this }} represents the existing target table.
- s represents the source table.
- t represents the target table.
- NOT EXISTS filters out customers who are already present in the target table.
Therefore, only new customers are passed to the merge operation.



### Scenario 

Scenario	                                  SCD Type 0 behavior

New customer	                                    Insert
Existing customer name changed	                    Ignore
Existing customer segment changed	                Ignore
Existing customer country changed	                Ignore
Existing customer state changed	                    Ignore
Customer deleted from source	                    Retain original record
Deleted customer reappears	                        Ignore

