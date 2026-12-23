{{ config(materialized='table') }}

/*
  mart_payment_behavior
  ----------------------
  Aggregates orders by installment bucket AND by payment type.
  Business questions:
    - Do customers paying in more installments spend more per order?
    - Does payment type (credit card vs voucher vs boleto) predict basket size?
    - Which payment type has the highest cancellation rate?

  Two grains exposed via UNION ALL:
    1. installment_bucket grain  — for "does installment count correlate with spend?"
    2. payment_type grain        — for "which method drives AOV and cancellation?"

  Streamlit dashboard can filter by dimension_type to show either view.

  Grain: one row per installment_bucket OR payment_type (dimension_type column distinguishes).
*/

with orders as (
    select * from {{ ref('int_orders_enriched') }}
),

payments as (
    select * from {{ ref('stg_payments') }}
),

-- One row per order and payment type. An order can have several payment rows
-- (for example multiple vouchers), which would otherwise repeat the order total.
order_payment_types as (
    select
        order_id,
        payment_type,
        sum(payment_value)  as type_payment_value
    from payments
    group by order_id, payment_type
),

orders_with_payments as (
    select
        o.order_id,
        o.order_status,
        o.total_order_value,
        o.review_score,
        p.payment_type,
        p.type_payment_value
    from orders o
    inner join order_payment_types p on o.order_id = p.order_id
),

-- Averages below are cast because Redshift's AVG keeps only the scale of its input:
-- integers lose all decimals, and a 1.0/0.0 flag keeps one.
-- Grain 1: installment bucket
installment_agg as (
    select
        'installment_bucket'                            as dimension_type,
        case
            when max_installments = 1  then '1 (cash/single)'
            when max_installments <= 3 then '2-3'
            when max_installments <= 6 then '4-6'
            when max_installments <= 12 then '7-12'
            else '13+'
        end                                             as dimension_value,
        count(*)                                        as order_count,
        round(avg(total_order_value), 2)                as avg_order_value,
        round(sum(total_order_value), 2)                as total_revenue,
        round(avg(cast(review_score as double precision)), 2)
                                                        as avg_review_score,
        round(avg(cast(case when order_status = 'canceled' then 1 else 0 end as double precision)) * 100, 1)
                                                        as cancellation_rate_pct
    from orders
    where max_installments is not null
    group by 1, 2
),

-- Grain 2: payment type
payment_type_agg as (
    select
        'payment_type'                                  as dimension_type,
        payment_type                                    as dimension_value,
        count(*)                                        as order_count,
        round(avg(total_order_value), 2)                as avg_order_value,
        round(sum(type_payment_value), 2)               as total_revenue,
        round(avg(cast(review_score as double precision)), 2)
                                                        as avg_review_score,
        round(avg(cast(case when order_status = 'canceled' then 1 else 0 end as double precision)) * 100, 1)
                                                        as cancellation_rate_pct
    from orders_with_payments
    where payment_type is not null
    group by 1, 2
)

select * from installment_agg
union all
select * from payment_type_agg
order by dimension_type, order_count desc