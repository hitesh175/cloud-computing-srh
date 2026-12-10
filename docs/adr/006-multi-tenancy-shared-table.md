# ADR 006: One shared events table with row-level access, not a dataset per shipper

## Status
Proposed

Date: 2026-12-10

## Context
Launch customer: Brightwave Electronics (SHP03), air only. Targets: freshness 5 minutes, 98% on time on every lane, and $35 a month, which the evolution brief turns into the average cost per shipper across 25 shippers.

Today the platform has one shipper. Air events come in through the App Engine webhook, go to Pub/Sub, and a BigQuery subscription writes them into one events table. The reliability and exec views read from that table.

The brief adds 24 shippers in six months, about four times today's events. Three of its rules decide this design:
- no shipper may ever see another's data, including in a shared table or dashboard;
- a departing shipper's data must be gone within 30 days, everywhere;
- adding a shipper must be routine, not a redesign.

The market benchmark also needs to read across all shippers on a lane, which a fully separated design makes harder.

## Options considered
1. **A Google Cloud project per shipper:** the strongest separation, with its own billing and IAM. But 25 copies of the webhook, topic, tables, alerts and Terraform, 25 budgets to watch, and the benchmark has to read across 25 projects.
2. **A BigQuery dataset per shipper:** separation by dataset permissions, one pipeline in front. But the BigQuery subscription writes to one table, so I would need a router (Dataflow or Cloud Run) to split events by shipper, and every view and scheduled query exists 25 times.
3. **One shared events table with a shipper_id column and a row access policy per shipper:** one pipeline, one set of views. Each shipper's group can only read rows where shipper_id is its own, enforced by BigQuery itself, not by my queries.

## Decision
We chose **option 3**, because it keeps the pipeline I built and tested (webhook, Pub/Sub, BigQuery subscription) unchanged apart from a shipper_id field, and adding a shipper becomes one Terraform variable that creates its row access policy and API key, about an hour of work.

The webhook rejects any event without a known shipper_id, so no row can land without an owner. The table is clustered by shipper_id, so one shipper's queries only scan its own rows.

Brightwave's secret launch shipments are the exception: they go to their own topic and dataset (see the impact table), because there even our own staff must not see them.

## Consequences
- **Cost:** row access policies cost nothing extra. Clustering keeps query cost per shipper roughly what Brightwave pays today, a few cents a month. Option 1 would add 25 sets of always-on monitoring and fixed costs.
- **Freshness:** unchanged at seconds to a minute, inside the 5 minute target, because the path from webhook to table does not change.
- **Complexity:** one policy per shipper, created by Terraform, and a test in CI that queries as one shipper and fails if any other shipper's row comes back.
- **What gets harder:** one mistake in a policy exposes data across shippers, so the CI test is not optional. Deleting a shipper means a DELETE on the shared table plus removing its archive folder, instead of dropping a whole dataset. A shipper that later demands its own project would need moving out.
