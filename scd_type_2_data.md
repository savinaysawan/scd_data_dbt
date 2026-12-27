# SCD Type 2 with dbt and Snowflake

## 1. Overview

Slowly Changing Dimension (SCD) Type 2 is a data warehousing technique used to maintain the complete history of changes made to a record.

In SCD Type 2, whenever an existing record changes, we expire the previous record and insert a new record instead of overwriting the historical data.

In dbt, we can implement SCD Type 2 using Snapshots.

## 2. Change tracking rules

| Column | Purpose |
|---|---|
| customerid | Unique key; must be stable and non-null |
| customername | Not monitored for changes |
| segment | Tracked |
| country | Tracked |
| state | Tracked |

A name-only change does not create a new version. If another tracked column changes, the new version includes the current source name. Changing the ID is treated as a different customer, not an update. Ensure each source customer ID is unique.

## 3. Project folder structure

The snapshot model customer_scd_type2.sql has been created to help track historical data changes.


```text
dbt_project/
├── models/
├── snapshots/
│   └── customer_scd_type2.sql
└── dbt_project.yml
```

## 4. Snapshot code

code for model `snapshots/customer_scd_type2.sql`.

```sql
{% snapshot customer_scd_type2 %}

{{
    config(
        target_database='TRANSFORM_DB',
        target_schema='SNAPSHOT_SCH',
        unique_key='customerid',
        strategy='check',
        check_cols=['segment', 'country', 'state'],
        hard_deletes='invalidate'
    )
}}

select
    customerid,
    customername,
    segment,
    country,
    state
from {{ source('RAW_DATA', 'RAW_CUSTOMERS') }}

{% endsnapshot %}
```

This uses the legacy SQL snapshot syntax and the dbt 1.9+ `hard_deletes` setting. For older dbt versions, use `invalidate_hard_deletes=True` instead of `hard_deletes='invalidate'`. The `RAW_DATA` source must be declared in your project. The actual schema name can depend on your project's schema naming configuration.

## 5. Run the snapshot

From the project root:

```bash
dbt snapshot --select customer_scd_type2
```

The first run creates the snapshot table. Subsequent runs compare the tracked columns and maintain history.

scd table data looks like this in snapshot table.

CUSTOMERID	CUSTOMERNAME	SEGMENT		COUNTRY			STATE			DBT_SCD_ID							DBT_UPDATED_AT	DBT_VALID_FROM	DBT_VALID_TO
AA-10315	Alex Avila		Consumer	United States	Texas			a2eb3809ea21f41af1b5b2cf1352bf90	12/27/2026 8:12	12/27/2026 8:12	
AA-10375	Allen Armold	Consumer	United States	Tennessee		230a54c2686e8955058577755c2efa08	12/27/2026 8:12	12/27/2026 8:12	

## 6. create a view  using snapshot incuding flag column 

```sql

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

```
Data looks like this in table.

CUSTOMERID	CUSTOMERNAME	SEGMENT	COUNTRY	STATE	START_DATE	END_DATE	CURRENT_FLAG
AA-10315	Alex Avila	Consumer	United States	Texas	12/27/2026 8:12		Y
AA-10375	Allen Armold	Consumer	United States	Tennessee	12/27/2026 8:12		Y


## 7. Test a change

Update a tracked source column in Snowflake:Earier consumer belongs to texas now changing his state to Washington.

```sql
UPDATE TRANSFORM_DB.RAW_SCH.RAW_CUSTOMERS
SET state = 'Washington'
WHERE CUSTOMERID = 'AA-10315';
```

One row get updated based on above changes.

Run snapshot and downstream model again. 
```bash
dbt snapshot --select customer_scd_type2
```
Run the model:

```bash
dbt run --select customer_scd_type2_final
```


## 7. Expected output

data on snapshot table.

CUSTOMERID	CUSTOMERNAME	SEGMENT	COUNTRY	STATE	DBT_SCD_ID	DBT_UPDATED_AT	DBT_VALID_FROM	DBT_VALID_TO
AA-10315	Alex Avila	Consumer	United States	Washington	f7fc4802136cec2d30c0f92378719b0d	12/27/2026 8:47	12/27/2026 8:47	
AA-10315	Alex Avila	Consumer	United States	Texas	a2eb3809ea21f41af1b5b2cf1352bf90	12/27/2026 8:12	12/27/2026 8:12	12/27/2026 8:47

data on view.

CUSTOMERID	CUSTOMERNAME	SEGMENT	COUNTRY	STATE	START_DATE	END_DATE	CURRENT_FLAG
AA-10315	Alex Avila	Consumer	United States	Texas	12/27/2026 8:12	12/27/2026 8:47	N
AA-10315	Alex Avila	Consumer	United States	Washington	12/27/2026 8:47		Y


## 8. Expected behaviour

| Scenario | Behaviour |
|---|---|
| New customer | Insert a new active version |
| Tracked column changes | Expire old version and insert new version |
| Only customername changes | No new version; snapshot name remains unchanged |
| No changes | No action |
| Source customer deleted | Expire active version with hard_deletes='invalidate' |

Snapshots only capture changes observed when they run. Changes that occur and are reversed between runs may not be captured.
