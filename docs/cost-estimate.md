# Cost estimate

Launch customer: Brightwave Electronics, SHP03 (budget $120 per month since 11 December, $35 before)

## What I've spent so far

From **Billing → Reports**, project `project-410db1fc-cf1a-4d5d-a93`, grouped by service, with promotional credits switched off. The project moved to my own billing account after a billing outage on 25 November, so this is what that account has billed since then. All of it was paid by free-trial credits.

| Service | Usage cost | After free tier | What it was |
|---|---|---|---|
| Compute Engine | €27.78 | €27.78 | VMs: mostly the GKE node, which ran idle for a week after the outage, plus the Dataflow and Dataproc workers |
| Kubernetes Engine | €32.10 | €0.00 | The cluster management fee, covered by GKE's free tier for one zonal cluster |
| Networking | €3.88 | €0.00 | Covered by free tier |
| Cloud Monitoring | €1.84 | €1.84 | Managed Prometheus metrics sent by the GKE node |
| Cloud Dataflow | €0.35 | €0.35 | The live and replay jobs in sessions 7 and 8 |
| BigQuery | €0.02 | €0.02 | Live tables, queries, the Pub/Sub subscription |
| Cloud Storage | €0.01 | €0.01 | Raw archive and staging buckets |
| Pub/Sub | €0.00 | €0.00 | Air events |
| **Total** | **€65.98** | **€30.00** | |

A company pays the usage cost, so €65.98 is the real number, not the €30 left after free tiers. Free trial credits paid all of it, and a company has none. From here on every estimate is at Google's list price with no free tier and no credits, as the course asks.

Almost all of it is the ocean side of the platform: the GKE node for Kafka, its cluster fee and the Dataflow worker. The air path that Brightwave uses (App Engine, Pub/Sub, BigQuery, Cloud Storage) cost a few cents, because test traffic only ran for a few hours at a time.

The biggest lesson was the idle week. After the billing outage the cluster recovered on its own and kept a node running for about five days with nobody using it. Since then I scale the node to zero after every session, and a budget alert now warns me before that can happen again.

## What it would cost for a month in production

A production platform runs all 730 hours of the month. Estimates in US dollars at list price, with no free tier, based on the spend above (about $0.16 an hour for the node and its disks) and on Google's price pages. App Engine F1 instances cost $0.05 an hour in US regions and somewhat more in Frankfurt, so I use $0.07 to be safe.

### The full platform as built in the workshops

| Part of the platform | What runs | Per month |
|---|---|---|
| GKE node for Kafka | One `e2-standard-4`, 730 h, plus three 10 GB Kafka disks | about $125 |
| GKE cluster fee | One zonal cluster, $0.10 an hour | about $73 |
| Managed Prometheus | Metrics from the node | about $8 |
| Dataflow | One always-on `e2-standard-2` streaming worker | about $51 |
| The air path | Same as the next table | about $20 |
| **Total** | | **about $277** |

### What Brightwave actually needs: air only

Brightwave had 189 shipments in October, about 1,000 events a month, so the webhook is idle most of the time.

| Part of the platform | What runs | Per month |
|---|---|---|
| Webhook | App Engine standard F1. Each event wakes an instance, which is billed for about 15 minutes after the last request. At about 1.3 events an hour that is roughly a third of the month | about $17 (about $51 if it never went idle) |
| Pub/Sub and the BigQuery subscription | About 1,000 small events, at $40 and $50 per TiB | under $0.01 |
| BigQuery queries | Ops view used by Brightwave's team, the daily exec query, delay per lane. Each query is billed for at least 10 MB | about $1.50 |
| BigQuery and Cloud Storage storage | A few MB of events and daily files | under $0.10 |
| Monitoring | One alert condition ($0.10) and its time series, budget alerts are free | about $0.20 |
| Logging and deploys | A few hundred MB of logs, a few Cloud Build runs | about $1 |
| **Total** | | **about $20 (up to about $55)** |

## Against the budget

At list price the full workshop platform costs about $277 a month, more than twice the $120 budget and about eight times the old $35. The GKE node, its cluster fee and the Dataflow worker are about $250 of that. The air-only platform costs about $20 and meets the 5-minute freshness target, because the BigQuery subscription writes each event as it arrives (ADR 001).

The webhook is the biggest cost left, because App Engine bills by the instance hour. If Brightwave's traffic grew, the same code on Cloud Run would bill per request instead. At today's volume the difference is not worth the move.

## The budget alert fired

On 9 December the budget emailed me that "My Billing Account" is expected to reach 100% of the €35 budget by the end of December. Spend without credits was already €25.77 by 9 December, mostly the GKE node that ran idle until 2 December. It confirms the estimate above: the full workshop platform costs more than Brightwave pays, and the air-only platform is the one that fits.

## The new budgets (11 December)

The course raised Brightwave's budget from $35 to $120 a month, and set the redesign at $60 per shipper on average, $1,500 a month for all 25.

At list price my platform costs about $20 a month, so it fits $120 with room, and it would also have fitted the old $35. I don't change the design. I checked whether the extra room is worth spending on anything I dropped:

- Kafka on GKE: the node and cluster fee are about $200 a month, over $120 on their own, for no gain on three air lanes. Still out.
- Dataflow: one worker at about $51 would fit next to the $20. But the BigQuery subscription meets the 5-minute target without it, and the `air_events` view already drops duplicate events. Dataflow would cost $51 a month and give Brightwave nothing it doesn't already have. Still out.
- Spark on Dataproc and Databricks: still nothing they would do better for a few MB a month. Still out.

ADRs 001 to 005 were written against the $35 budget and with free tiers in their tables. Their decisions still hold at list price and $120: in each one the cheaper option also met the target, so neither the budget nor the free tier was the only reason.

The budget alert now uses $120.

## Cost at 25 shippers

Estimates in US dollars at list price, no free tier, for a full month of the redesigned air platform (docs/architecture/v2.svg). 25 shippers send about 25 times Brightwave's events, around 25,000 a month, with bursts of 20 times normal during Brightwave launches. The redesign may cost $60 per shipper on average, $1,500 a month in total.

| Part | Shared or per shipper | Per month, all 25 |
|---|---|---|
| App Engine webhook, at least one instance always warm for the 99.5% target, a second one during bursts | Shared | about $60 |
| Pub/Sub and BigQuery subscriptions, air-events and launch-events | Shared | under $0.10 |
| Cloud Run: shipper API and launch notifier, scale to zero | Shared | about $5 |
| API Gateway, $3 per million calls | Shared | about $3 |
| BigQuery queries: 25 ops views, the API reloading its table once a minute, notifier during launches, daily benchmark and exec table | Per shipper | about $12 |
| BigQuery storage, shared events table clustered by shipper_id | Per shipper | under $1 |
| Raw archive, dual-region bucket with turbo replication, one folder per shipper | Per shipper | about $1 |
| Monitoring alerts and logging | Shared | about $4 |
| Dev and staging, same services, scaled to zero when nobody tests | Shared | about $10 |
| Cloud Build and Artifact Registry for CI | Shared | about $2 |
| **Total** | | **about $100, about $4 per shipper** |

That is about 7% of the $1,500 total and of the $60 average per shipper. The webhook is more than half of it, because one instance stays warm all month for the availability target.

### The 26th shipper

A new shipper adds its own queries, storage and archive: about $0.50 a month, plus about an hour of work to add its shipper_id to Terraform, which creates its row access policy and API key (ADR 006). The shared parts don't grow until the volume is many times higher.

### What would break the budget

- **Ocean shippers on Kafka.** If the company keeps Kafka for ocean shippers, "staying up" means a regional GKE cluster with a node in each of three zones: about $375 for the nodes, about $73 for the cluster fee and about $51 for the Dataflow worker, so about $500 a month. Split 25 ways that is about $20 per shipper, which would fit inside $60, but Brightwave would be paying for a cluster it never uses. If ocean shippers need Kafka, it runs on its own, and the air path stays on managed services.
- **Brightwave launches.** 20 times normal air traffic for 48 hours adds Pub/Sub messages, webhook instances and Cloud Run calls: a few dollars per launch, because nothing has to be sized in advance.
- **An idle node again.** The real risk is the one I already had: something left running. The budget alert for the redesign is set at $1,500 a month.
