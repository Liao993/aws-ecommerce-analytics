{{ config(materialized='table') }}

/*
  mart_delivery_analysis
  -----------------------
  Aggregates delivery performance by origin-destination corridor.
  Business question: Which state-to-state routes have the worst delivery delays?

  Grain: one row per corridor (origin_state + destination_state).
*/

with delivery as (
    select * from {{ ref('int_delivery_analysis') }}
),

-- The intermediate model has one row per item. Collapse to one row per order and
-- corridor so that multi-item orders do not weigh more than single-item ones.
corridor_orders as (
    select
        order_id,
        origin_state,
        destination_state,
        corridor,
        delay_days,
        actual_delivery_days,
        estimated_delivery_days,
        is_on_time,
        count(*)            as item_count,
        sum(freight_value)  as freight_value
    from delivery
    group by 1, 2, 3, 4, 5, 6, 7, 8
),

-- Integer columns are cast because Redshift's AVG drops decimals on integers.
final as (
    select
        origin_state,
        destination_state,
        corridor,
        count(*)                                    as order_count,
        round(avg(cast(delay_days as double precision)), 1)
                                                    as avg_delay_days,
        round(avg(cast(actual_delivery_days as double precision)), 1)
                                                    as avg_actual_delivery_days,
        round(avg(cast(estimated_delivery_days as double precision)), 1)
                                                    as avg_estimated_delivery_days,
        round(sum(case when is_on_time = 0 then 1 else 0 end)
              * 100.0 / count(*), 1)                as late_pct,
        round(sum(freight_value) / sum(item_count), 2)
                                                    as avg_freight_value
    from corridor_orders
    group by origin_state, destination_state, corridor
    having count(*) >= 10  -- Filter corridors with < 10 orders (statistically unreliable)
)

select
    *,
    -- Rank corridors by delay: 1 = worst performer
    row_number() over (order by avg_delay_days desc)    as delay_rank
from final
order by avg_delay_days desc