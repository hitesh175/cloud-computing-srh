# ADR 007: Stay up with managed regional services and a dual-region archive

## Status
Proposed

Date: 2026-12-10

## Context
Launch customer: Brightwave Electronics (SHP03). Freshness 5 minutes, 98% on time on every lane, $60 per shipper per month on average ($1,500 for all 25).

The evolution brief promises shippers the ops view 99.5% of every month, which is under four hours of downtime. One zone going down must not take the platform down, and losing a whole region may cost at most one hour of data.

Today my GKE cluster runs in one zone, and the raw archive is a single-region bucket in europe-west3. The air path Brightwave uses does not touch GKE: App Engine, Pub/Sub and BigQuery already run across the zones of a region without me doing anything.

## Options considered
1. **Regional GKE with a node in each of three zones:** keeps Kafka for everything, survives a zone. About $375 a month for nodes plus about $73 for the regional cluster fee, and it still does nothing for a region loss.
2. **Managed services only on the air path, archive in one region:** survives a zone at no extra cost, but a region loss could lose everything since the last export.
3. **Managed services only on the air path, plus a dual-region archive with turbo replication:** survives a zone, and the archive in a second region is at most 15 minutes behind.

## Decision
We chose **option 3**. Zone failures are handled by Google inside App Engine, Pub/Sub and BigQuery, which are all regional services. For a region loss, the archive is a custom dual-region bucket (europe-west3 and europe-west4) with turbo replication, which Google targets at 15 minutes, well inside the one hour allowed.

To come back after a region loss, Terraform takes the region as a variable. I create the webhook, topic subscription and BigQuery dataset in europe-west4 and reload the last 30 days from the archive. The airlines call a hostname I control, so I point its DNS record at the new webhook. I estimate about two hours in total, which fits inside the four hours a month the contract allows, once.

## Consequences
- **Cost:** about $1.25 a month for the dual-region archive at 25 shippers, against roughly $450 for a regional GKE cluster.
- **Freshness:** unchanged in normal running. During a region recovery the ops view is stale until the reload finishes.
- **Complexity:** a recovery runbook, and a test of it in the staging project once a quarter. A recovery that has never been tested is a guess.
- **What gets harder:** App Engine cannot move region, so the stand-in webhook in the second region runs on Cloud Run with the same code. Two ways of running the same webhook have to stay in sync.
