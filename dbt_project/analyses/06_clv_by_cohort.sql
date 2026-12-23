/*
  Analysis: Customer Lifetime Value by Cohort (Cumulative)
  ==========================================================
  Business Question : For each acquisition cohort, how does cumulative customer
                      spend grow over the months following first purchase?
  SQL Pattern       : Monthly spend per cohort; SUM() OVER with
                      ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW, divided by
                      the full cohort size so that every customer counts
  Tables Used       : dev_intermediate.int_customer_enriched

  Finding           : Customers are worth almost exactly their first order. Across cohorts of at
                      least 50 customers, item spend in the month of first purchase is R$127-160 per
                      customer, and three months later it has grown by less than R$2. No cohort
                      stands out once small ones are excluded.

  So What           : With so little follow-on spend, the first order has to pay back the
                      acquisition cost. Spend is divided by the whole cohort and not only by
                      returning customers, because averaging over the few who came back makes
                      lifetime value look many times larger than it is.
*/

WITH orders AS (
    SELECT
        customer_unique_id,
        cohort_month,
        order_value,
        DATEDIFF('month', first_order_timestamp, order_purchase_timestamp)
                                                                    AS months_since_first
    FROM {{ ref('int_customer_enriched') }}
),

cohort_size AS (
    SELECT
        cohort_month,
        COUNT(DISTINCT customer_unique_id)                          AS cohort_customers
    FROM orders
    GROUP BY cohort_month
    HAVING COUNT(DISTINCT customer_unique_id) >= 50   -- Small cohorts are noise
),

monthly_spend AS (
    SELECT
        cohort_month,
        months_since_first,
        COUNT(DISTINCT customer_unique_id)                          AS active_customers,
        SUM(order_value)                                            AS spend
    FROM orders
    GROUP BY cohort_month, months_since_first
)

SELECT
    m.cohort_month,
    c.cohort_customers,
    m.months_since_first,
    m.active_customers,
    ROUND(
        SUM(m.spend) OVER (
            PARTITION BY m.cohort_month
            ORDER BY m.months_since_first ASC
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) / c.cohort_customers
    , 2)                                                            AS cumulative_spend_per_customer
FROM monthly_spend m
INNER JOIN cohort_size c
    ON m.cohort_month = c.cohort_month
ORDER BY m.cohort_month ASC, m.months_since_first ASC;
