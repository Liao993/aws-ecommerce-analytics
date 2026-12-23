/*
  Analysis: Seller Performance Matrix
  ====================================
  Business Question : Which sellers are high-revenue but low-rated (the risk quadrant),
                      and what is the on-time delivery rate for each revenue/review quadrant?
  SQL Pattern       : SELECT from pre-computed mart; CASE WHEN for quadrant labelling;
                      GROUP BY aggregation over NTILE-scored data
  Tables Used       : dev_marts.mart_seller_performance

  Finding           : 484 sellers fall in the Revenue Risk quadrant (Q4 revenue, Q1-Q2 review). They
                      earn R$16,538 on average and deliver 88.8-93.4% of orders on time, against
                      94.6% for Star Sellers (Q4/Q4). Only 26 sellers are Star Sellers. Hidden Gems
                      (Q1-Q2 revenue, Q4 review) deliver 98% on time but earn R$230 on average.

  So What           : Revenue Risk sellers are the first group to act on: they account for 61% of
                      all seller revenue and are late more often than well-rated peers. At every
                      revenue level, the lowest review quartile has the lowest on-time rate, so on-
                      time delivery is a sensible first KPI. Many Hidden Gems have very few orders,
                      so their near-perfect scores need care.
*/

-- Quadrant summary: avg on-time rate and seller count per revenue/review quadrant
SELECT
    revenue_quartile,
    review_quartile,
    CASE
        WHEN revenue_quartile = 4 AND review_quartile = 4 THEN 'Star Sellers'
        WHEN revenue_quartile = 4 AND review_quartile <= 2 THEN 'Revenue Risk'
        WHEN revenue_quartile <= 2 AND review_quartile = 4 THEN 'Hidden Gems'
        ELSE 'Middle Pack'
    END                                         AS quadrant_label,
    COUNT(*)                                    AS seller_count,
    ROUND(AVG(on_time_pct), 1)                  AS avg_on_time_pct,
    ROUND(AVG(total_revenue), 0)                AS avg_revenue,
    ROUND(AVG(avg_review_score), 2)             AS avg_review_score,
    ROUND(AVG(avg_delay_days), 1)               AS avg_delay_days
FROM {{ ref('mart_seller_performance') }}
GROUP BY 1, 2, 3
ORDER BY revenue_quartile DESC, review_quartile DESC;

-- Detail view: top 10 Revenue Risk sellers (high revenue, low review score)
SELECT
    seller_id,
    seller_state,
    total_revenue,
    avg_review_score,
    on_time_pct,
    order_count,
    review_score_bucket
FROM {{ ref('mart_seller_performance') }}
WHERE revenue_quartile = 4
  AND review_quartile <= 2
ORDER BY total_revenue DESC
LIMIT 10;