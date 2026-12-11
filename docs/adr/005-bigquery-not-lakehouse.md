# ADR 005: Keep BigQuery as the warehouse, not a Databricks lakehouse

## Status
Accepted

Date: 2026-12-09

## Context
In session 9 I loaded my raw archive into Databricks Free Edition and refined it into bronze (249,814 messages), silver (249,695 events) and gold Delta tables. Gold matched the batch table from session 8 exactly. Delta time travel restored silver after a deliberate mistake, and MLflow tracked a first delay model (accuracy 0.741 with the carrier, against 0.554 for always predicting "on time").

Brightwave's data is a few MB a month, its budget is $35 a month, and everything it needs (live table, views, reliability table, alert) already runs in BigQuery.

## Options considered
1. **BigQuery only:** serverless, a few dollars a month at this size even at list price, already holds the live and batch tables.
2. **Databricks lakehouse:** Delta tables with history, notebooks and MLflow in one place. A second platform with its own compute, permissions and bill.
3. **Both:** BigQuery for reporting, Databricks for model work.

## Decision
We chose **BigQuery only**, because Brightwave has no workload that BigQuery can't serve, and a second platform would add cost and moving parts against a $35 budget.

## Consequences
- **Cost:** $0 extra. Databricks compute would be paid on top.
- **Freshness:** unchanged, everything stays in one place.
- **Complexity:** one platform to secure and monitor.
- **What gets harder:** no Delta time travel (BigQuery's own time travel only goes back 7 days), and model tracking would need another tool. If Brightwave wanted delay prediction as a product, option 3 becomes worth a new ADR.
