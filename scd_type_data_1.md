# SCD Type 1 using dbt and Snowflake

## Overview

SCD Type 1 overwrites existing values without maintaining history. New customers are inserted; existing customers are updated. Source deletions do not delete target rows with this model.

## dbt model: `scd_type_1.sql`

```sql
{{
    config(
        materialized='incremental',
        unique_key='customer_id',
        incremental_strategy='merge',
        alias='customer_details_data_tbl'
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
```

## Configuration

- `incremental`: creates the table on the first run and processes incoming rows on subsequent runs.
- `unique_key`: matches source and target by customer ID.
- `merge`: updates matched rows and inserts unmatched rows.
- `alias`: sets the target table name.

Unlike SCD Type 0, do not filter out existing IDs: they need to be updated.

## Batch 1: Initial source data

CUSTOMERID	CUSTOMERNAME	SEGMENT	COUNTRY	STATE
AA-10315	Alex Avila	Consumer	    US	Texas
AA-10375	Allen Armold	Consumer	United States	Tennessee


Run:

```bash
dbt run --select scd_type_1
```

All  rows are inserted on the first run.

## Target tabe after first run 
AA-10315	Alex Avila	Consumer	US	Texas
AA-10375	Allen Armold	Consumer	United States	Tennessee

## Batch 2: Updated source data

CUSTOMERID	CUSTOMERNAME	SEGMENT	COUNTRY	STATE
AA-10315	Alex Avila	Consumer	    United States	Texas
AA-10375	Allen Armold	Consumer	United States	Tennessee

Replace the source data with batch 2 and run the model again.

| Customer ID | Operation |
|---|---|
| AA-10315 | Update country |

AA-10315	Alex Avila	Consumer	United States	Texas
AA-10375	Allen Armold	Consumer	United States	Tennessee

## Final target data

AA-10315	Alex Avila	Consumer	United States	Texas
AA-10375	Allen Armold	Consumer	United States	Tennessee

The original values are overwritten. No historical rows are retained. By default, `updated_at` is refreshed for all matched rows.

## Optional: update only changed records

To avoid updating unchanged rows, add the following after the source query:

```sql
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
```

`EQUAL_NULL` is Snowflake's null-safe equality function. This filter passes only new or changed rows to the merge, so unchanged rows retain their timestamp.



Use the appropriate database and schema for your target. The duplicate query should return no rows. Ensure source customer IDs are unique and non-null; `unique_key` does not enforce uniqueness.

## SCD Type 0 vs Type 1

| Feature | Type 0 | Type 1 |
|---|---|---|
| Insert new customers | Yes | Yes |
| Update existing customers | No | Yes |
| Preserve original values | Yes | No |
| Maintain history | No | No |

## Conclusion

SCD Type 1 is useful when only the latest customer information is needed. The incremental merge inserts new customers and overwrites existing values, without maintaining historical versions.
