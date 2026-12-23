/*
  Analysis: Customer Cohort Retention
  =====================================
  Business Question : What percentage of customers in each acquisition cohort made a
                      repeat purchase within 30, 60, and 90 days?

  SQL Pattern       : GROUP BY DATE_TRUNC cohort month; AVG on binary flags;
                      HAVING to filter cohorts with enough customers to be meaningful

  Tables Used       : dev_marts.mart_customer_cohorts

  Finding           : Repeat purchases are rare. Of 94,990 customers, 0.6% bought again within 30
                      days, 1.0% within 60 days and 1.2% within 90 days. 3.0% ever placed a second
                      order. The largest cohort (2017-11, 7,190 customers) is typical, with 0.8%
                      returning within 30 days. The latest cohorts have had less time to return.

  So What           : Revenue growth in 2016-2018 came almost entirely from new customers. With so
                      few repeat buyers, even a small gain in retention would be large relative to
                      today's rate, which makes a post-purchase email or loyalty test a cheap
                      experiment to run.
*/

-- Retention rates by acquisition cohort month
SELECT
    cohort_month,
    COUNT(*)                                                AS cohort_size,
    ROUND(AVG(CAST(repeat_within_30d AS DOUBLE PRECISION)) * 100, 1) AS retention_30d_pct,
    ROUND(AVG(CAST(repeat_within_60d AS DOUBLE PRECISION)) * 100, 1) AS retention_60d_pct,
    ROUND(AVG(CAST(repeat_within_90d AS DOUBLE PRECISION)) * 100, 1) AS retention_90d_pct,
    ROUND(AVG(CAST(is_repeat_customer AS DOUBLE PRECISION)) * 100, 1) AS lifetime_repeat_pct
FROM {{ ref('mart_customer_cohorts') }}
GROUP BY 1
HAVING COUNT(*) >= 50   -- Filter cohorts too small to be meaningful
ORDER BY cohort_month ASC;

-- Overall summary: platform-wide repeat rates
SELECT
    COUNT(*)                                                AS total_customers,
    ROUND(AVG(CAST(repeat_within_30d AS DOUBLE PRECISION)) * 100, 1) AS platform_30d_pct,
    ROUND(AVG(CAST(repeat_within_60d AS DOUBLE PRECISION)) * 100, 1) AS platform_60d_pct,
    ROUND(AVG(CAST(repeat_within_90d AS DOUBLE PRECISION)) * 100, 1) AS platform_90d_pct,
    ROUND(AVG(CAST(is_repeat_customer AS DOUBLE PRECISION)) * 100, 1) AS platform_lifetime_repeat_pct
FROM {{ ref('mart_customer_cohorts') }};