# AWS E-Commerce Analytics Pipeline

A daily pipeline that turns nine raw e-commerce CSV files into tested warehouse tables and a dashboard for sellers, delivery, payments and customers. If orders, order items or reviews fail their quality checks, nothing reaches the warehouse.

**Stack:** AWS S3, Glue (PySpark), Redshift Serverless · Airflow · dbt · Great Expectations · Terraform · Docker · Streamlit · GitHub Actions

![Airflow DAG](docs/screenshots/airflow_dag_screenshot.png)

## The problem

A marketplace holds orders, payments, reviews, customers and sellers in separate files. Questions such as "which high-revenue sellers have poor reviews?" need all of them joined, and a dashboard is only useful if bad data can't slip into it unnoticed.

I built this around the public [Olist dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce): about 99,000 Brazilian orders from 2016 to 2018.

## How it works

![AWS architecture](docs/architecture/aws_architecture_design.png)

1. **Ingest:** a Glue crawler catalogues the CSVs in S3. A PySpark job converts them to Parquet, partitioning orders and reviews by year and month.
2. **Gate:** Great Expectations checks orders, reviews and order items in parallel. Any failure stops the run and writes a JSON failure report to S3.
3. **Load:** a second Glue job loads all nine tables into Redshift and compares row counts with the source.
4. **Transform:** dbt builds staging, intermediate and mart layers, then runs its tests.
5. **Serve:** a five-tab Streamlit dashboard reads the marts.

Airflow runs the whole chain daily at 06:00.

## What is in the repository

| Area | What I built |
| --- | --- |
| Transformation | 8 staging models, 4 intermediate models, 6 marts, 2 snapshots |
| Data tests | 123 dbt tests, plus 3 Great Expectations suites before loading |
| Infrastructure | Terraform for S3, the Glue jobs and crawler, an EC2 host, and IAM roles for different team members |
| CI | Every pull request to `develop` runs the dbt staging tests |
| Analysis | 7 SQL analyses covering sellers, delivery, retention, payments, reviews, lifetime value and the order funnel |

The marts cover seller performance, delivery routes, customer cohorts, payment behaviour, product categories and RFM segments (recency, frequency and spend).

![RFM segmentation tab](docs/screenshots/tab5_rfm_segmentation.png)

## What the data shows

| Question | Finding |
| --- | --- |
| Do late deliveries hurt reviews? | Yes, strongly. 9% of on-time orders get 1 or 2 stars. That rises to 32% at 1 to 3 days late and 68% at 4 to 7 days. |
| Which sellers need attention first? | 484 sellers with top-quartile revenue but ratings in the lower half. They bring in 61% of seller revenue. |
| Do customers come back? | Rarely. 1.2% buy again within 90 days, and 3% ever do. |
| Do installments go with bigger baskets? | Yes. The average order is R$121 with one payment and R$336 with 7 to 12. |

![On-time delivery rate by seller revenue and review quartile](docs/screenshots/tab1_seller_performance.png)

*These figures and this chart come from running the dbt models and the dashboard on DuckDB with the full public dataset.*

## Decisions worth explaining

- **Check before loading and after modelling.** Great Expectations catches bad files, and dbt tests catch bad SQL. Either one alone leaves a gap.
- **Find the real customer key.** `customer_id` looks like a person but is generated per order. I used `customer_unique_id` for retention and RFM. Otherwise every repeat customer would look new.
- **Handle a messy key openly.** `review_id` is not fully unique in the source. The gate checks that at least 90% are unique, and staging keeps the latest answer for each review and order.
- **Prevent row multiplication.** The geolocation file has about 1 million rows for 19,000 zip codes, so I reduce it to one centroid per zip code before joining. Seller and delivery metrics are reduced to one row per order first, so an order with three items counts once.
- **Cast before averaging.** Redshift's `AVG` drops the decimals of whole-number columns, which turns a 93% on-time rate into 0. The marts cast those columns first.
- **Keep dbt out of the Airflow image.** Airflow calls dbt in its own container, which avoids dependency conflicts and lets me rerun the same command by hand.

The [data model decision log](docs/architecture/data_model_decisions.md) covers the target star schema and the trade-offs behind it.

## Run it

You need Docker, an AWS account and a Redshift Serverless workgroup, which you create separately.

```bash
git clone https://github.com/Liao993/aws-ecommerce-analytics.git
cd aws-ecommerce-analytics
cp .env.example .env          # add your AWS and Redshift details

docker compose run terraform init
docker compose run terraform plan
docker compose run terraform apply

docker compose up airflow-init
docker compose up -d
```

Set your own bucket name in the Terraform variables and in the Glue, Great Expectations and Airflow config files. You also need a dbt profile named `olist_ecommerce` in `~/.dbt/profiles.yml`. Airflow is at `localhost:8080` and the dashboard at `localhost:8503`.

These commands create billable AWS resources. Run `docker compose run terraform destroy` when you finish, and remove the Redshift workgroup yourself.

## Known limitations

- **The latest model changes have not run on Redshift yet.** They were tested on DuckDB with the full dataset, where all 123 model and seed tests pass.
- **The star schema is a design, not yet a set of tables.** The marts are built from the intermediate models. The fact and dimension tables in `docs/architecture` are the next step.
- **Failure alerts only go to the Airflow log.** Sending them to SNS is planned.

---

Built by **Henry Liao**, data and analytics engineer. More projects on my [GitHub profile](https://github.com/Liao993), and I write about data and AI engineering on [Medium](https://medium.com/@lhungen).
