/*
  Analysis: Delivery Delay Root Cause
  =====================================
  Business Question : Which origin-to-destination state corridors have the worst average
                      delivery delays, and how late are they?
  SQL Pattern       : SELECT + ORDER BY from pre-ranked mart; LIMIT for top-N
  Tables Used       : dev_marts.mart_delivery_analysis

  Finding           : Across 213 corridors with at least 10 orders, no corridor averages a positive
                      delay. Orders take 17 days on average against an estimate of 30. The corridor
                      closest to its estimate, MA→ES, is 2.4 days early, but 46% of its 13 orders
                      were late. Across all of these corridors, 6.7% of orders arrive late. The rate
                      is similar for high-volume (7.0%) and low-volume (8.2%) corridors.

  So What           : Average delay hides the problem because the estimates are so generous. The
                      late rate and the actual delivery time are more useful. SP→AL (256 orders, 24%
                      late) and SP→MA (493 orders, 19% late) have enough volume to investigate
                      first. Estimates could be tightened on short routes such as DF→DF (5 days
                      actual against 13 estimated).
*/

-- Top 15 worst corridors by average delay days
SELECT
    delay_rank,
    corridor,
    origin_state,
    destination_state,
    order_count,
    avg_delay_days,
    avg_actual_delivery_days,
    avg_estimated_delivery_days,
    late_pct,
    avg_freight_value
FROM {{ ref('mart_delivery_analysis') }}
ORDER BY delay_rank ASC
LIMIT 15;

-- Corridor volume vs delay: are high-volume corridors worse or better?
SELECT
    CASE
        WHEN order_count >= 500  THEN 'High volume (500+)'
        WHEN order_count >= 100  THEN 'Mid volume (100-499)'
        ELSE 'Low volume (10-99)'
    END                                         AS volume_bucket,
    COUNT(*)                                    AS corridor_count,
    ROUND(AVG(avg_delay_days), 1)               AS avg_delay_days,
    ROUND(AVG(late_pct), 1)                     AS avg_late_pct
FROM {{ ref('mart_delivery_analysis') }}
GROUP BY 1
ORDER BY avg_delay_days DESC;