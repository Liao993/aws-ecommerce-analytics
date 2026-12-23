/*
  Analysis: Review Score Predictors
  ===================================
  Business Question : Does delivery delay predict low review scores? What percentage of
                      late orders receive a review score of 1 or 2?
  SQL Pattern       : Delay bucket CASE WHEN at order grain; conditional AVG for the
                      low-review rate; category ranking from a mart

  Tables Used       : dev_intermediate.int_orders_enriched, dev_marts.mart_category_performance

  Finding           : Late delivery goes with bad reviews. 9.3% of orders that arrive on time get a
                      score of 1 or 2. That rises to 32% at 1-3 days late, 68% at 4-7 days and about
                      80% beyond a week. The average score falls from 4.29 to about 1.7. Among
                      categories with at least 100 orders, office_furniture is rated lowest (3.51),
                      while bed_bath_table combines a below-average score (3.92) with high volume
                      (9,272 orders, R$1.02M).

  So What           : The first few days after the promised date matter most, so an early warning
                      for orders about to miss their date is worth more than shortening delivery
                      overall. This question has to be asked per order: averaged by corridor, every
                      route looks early and the effect disappears.
*/

-- Review score by delay bucket, one row per delivered and reviewed order
SELECT
    CASE
        WHEN delivery_delay_days <= 0   THEN '1. On time or early'
        WHEN delivery_delay_days <= 3   THEN '2. 1-3 days late'
        WHEN delivery_delay_days <= 7   THEN '3. 4-7 days late'
        WHEN delivery_delay_days <= 14  THEN '4. 8-14 days late'
        ELSE                                 '5. 15+ days late'
    END                                                     AS delay_bucket,
    COUNT(*)                                                AS order_count,
    ROUND(AVG(CAST(review_score AS DOUBLE PRECISION)), 2)   AS avg_review_score,
    ROUND(
        SUM(CASE WHEN review_score <= 2 THEN 1 ELSE 0 END) * 100.0 / COUNT(*)
    , 1)                                                    AS low_review_pct
FROM {{ ref('int_orders_enriched') }}
WHERE order_status = 'delivered'
  AND review_score IS NOT NULL
  AND delivery_delay_days IS NOT NULL
GROUP BY 1
ORDER BY 1;

-- Category-level review score vs delivery delay: worst categories
SELECT
    category_name_english,
    avg_review_score,
    avg_delay_days,
    order_count,
    total_revenue
FROM {{ ref('mart_category_performance') }}
WHERE avg_review_score IS NOT NULL
ORDER BY avg_review_score ASC
LIMIT 15;