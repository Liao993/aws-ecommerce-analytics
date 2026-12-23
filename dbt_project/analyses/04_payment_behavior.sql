/*
  Analysis: Payment Behavior
  ===========================
  Business Question : Does the number of payment installments predict basket size,
                      and is there an inflection point where more installments correlate
                      with meaningfully higher average order value?

  SQL Pattern       : Filter on dimension_type from UNION ALL mart; ORDER BY installment
                      bucket to surface the inflection point

  Tables Used       : dev_marts.mart_payment_behavior

  Finding           : Average order value rises with installments: R$121 for a single payment, R$136
                      for 2-3, R$183 for 4-6, R$336 for 7-12 and R$416 for 13 or more (185 orders).
                      Credit card is the main method (76,505 orders) with an average order of R$166,
                      against R$145 for boleto, R$143 for debit card and R$136 for orders that use a
                      voucher. Orders that use a voucher are cancelled most often (2.4% against
                      about 0.5%).

  So What           : Customers use installments for larger baskets. This is a correlation:
                      expensive items may simply lead people to choose installments. Showing
                      installment options earlier for high-value categories would be a reasonable
                      A/B test before drawing a stronger conclusion.
*/

-- Installment bucket analysis: AOV and cancellation rate by bucket
SELECT
    dimension_value                                         AS installment_bucket,
    order_count,
    avg_order_value,
    total_revenue,
    avg_review_score,
    cancellation_rate_pct
FROM {{ ref('mart_payment_behavior') }}
WHERE dimension_type = 'installment_bucket'
ORDER BY
    CASE dimension_value
        WHEN '1 (cash/single)' THEN 1
        WHEN '2-3'             THEN 2
        WHEN '4-6'             THEN 3
        WHEN '7-12'            THEN 4
        WHEN '13+'             THEN 5
    END;

-- Payment type analysis: which method has the highest cancellation rate?
SELECT
    dimension_value                                         AS payment_type,
    order_count,
    avg_order_value,
    avg_review_score,
    cancellation_rate_pct
FROM {{ ref('mart_payment_behavior') }}
WHERE dimension_type = 'payment_type'
ORDER BY avg_order_value DESC;