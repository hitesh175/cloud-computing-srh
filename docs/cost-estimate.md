# Cost estimate

Launch customer: Brightwave Electronics, SHP03 (budget $35 per month)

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

Almost all of it is the ocean side of the platform: the GKE node for Kafka and the Dataflow worker. The air path that Brightwave uses (App Engine, Pub/Sub, BigQuery, Cloud Storage) cost about three cents.

The biggest lesson was the idle week. After the billing outage the cluster recovered on its own and kept a node running for about five days with nobody using it. Since then I scale the node to zero after every session, and a budget alert at $35 now warns me before that can happen again.

## What it would cost for a month in production

A production platform runs all 730 hours of the month. Estimates in dollars, based on the spend above (about $0.16 an hour for the node and its disks) and on ADR 001 for Dataflow.

### The full platform as built in the workshops

| Part of the platform | What runs | Per month |
|---|---|---|
| GKE node for Kafka | One `e2-standard-4`, 730 h, plus three 10 GB Kafka disks | about $125 |
| GKE cluster fee | One zonal cluster | $0 (free tier) |
| Managed Prometheus | Metrics from the node | about $8 |
| Dataflow | One always-on `e2-standard-2` streaming worker | about $51 |
| Pub/Sub, BigQuery, Cloud Storage, App Engine | Air events, live tables, archive, webhook | under $1 |
| **Total** | | **about $185** |

### What Brightwave actually needs: air only

| Part of the platform | What runs | Per month |
|---|---|---|
| Webhook | App Engine standard, scales to zero between airline calls | $0 (free tier) |
| Pub/Sub topic and BigQuery subscription | A few MB of air events | under $0.01 |
| BigQuery | Live table, views, daily batch loads, a late-flight query every 5 minutes on a small table | $0 (inside the free 10 GB storage and 1 TiB of queries) |
| Cloud Storage | Raw archive and daily files | a few cents |
| Monitoring | The freshness alert and the budget | $0 |
| **Total** | | **under $1** |

## Against the budget

- **Full platform:** about $185 a month, roughly five times Brightwave's $35 budget. The GKE node and the Dataflow worker alone cost about $176.
- **Air-only platform:** under $1 a month, well inside the budget, and it still meets the 5-minute freshness target, because the BigQuery subscription writes each event within seconds (ADR 001).
- **What I would cut first:** the GKE node with Kafka and the Dataflow job. Brightwave ships only by air, so it loses nothing it uses. Kafka and Dataflow stay in the platform design for ocean shippers, where they belong on their own budget.

## The budget alert fired

On 9 December the budget emailed me that "My Billing Account" is expected to reach 100% of the €35 budget by the end of December. Spend without credits was already €25.77 by 9 December, mostly the GKE node that ran idle until 2 December. It confirms the estimate above: the full workshop platform costs more than Brightwave pays, and the air-only platform is the one that fits.

## Cost at 25 shippers

Estimates in dollars for a full month of the redesigned air platform (see docs/architecture/v2.svg), serving 25 shippers with about four times today's events. Brightwave's $35 is now the average each shipper may cost.

Every part of the redesign scales to zero or charges per use, so there is no always-on node like the GKE node that dominated my real spend.

| Part | Shared or per shipper | Per month, all 25 | Per shipper |
|---|---|---|---|
| App Engine webhook, one instance kept warm for the 99.5% target | Shared | about $10 | $0.40 |
| Pub/Sub, air-events and launch-events topics | Shared | $0 (well inside the free 10 GiB) | $0 |
| Cloud Run: shipper API and launch notifier | Shared | about $2 | $0.08 |
| API Gateway, one key and quota per shipper | Shared | $0 (inside 2 million free calls) | $0 |
| BigQuery queries: ops views, API reads, daily benchmark, scheduled exec table | Per shipper | about $5 | $0.20 |
| BigQuery storage, shared events table clustered by shipper_id | Per shipper | under $1 | under $0.04 |
| Raw archive, dual-region bucket with turbo replication, one folder per shipper | Per shipper | about $1.25 | $0.05 |
| Monitoring alerts, logging, budget | Shared | about $2 | $0.08 |
| Dev and staging environments, same services, mostly idle | Shared | about $5 | $0.20 |
| Terraform state bucket, GitHub Actions | Shared | $0 | $0 |
| **Total** | | **about $26** | **about $1.05** |

Free tiers apply once per billing account, so they cover a lot at this volume. Without any free tier the total is roughly $60 a month, about $2.40 per shipper. Either way it is far below the $35 average.

### The 26th shipper

A new shipper adds only its own storage, archive and queries: about $0.25 a month, plus about an hour of work to add its shipper_id to Terraform, which creates its row access policy and API key (ADR 006). The shared parts do not grow until volume is many times higher.

### What would break the budget

- **Ocean shippers on Kafka.** If the company keeps Kafka for ocean shippers, "staying up" means a regional GKE cluster with a node in each of three zones: about $375 for the nodes, about $73 for the regional cluster fee (the free tier only covers a zonal one) and about $51 for the Dataflow worker, so about $500 a month. Split 25 ways that is about $20 per shipper, still under $35, but Brightwave would be paying for a cluster it never uses. That is why the air path stays on its own managed services.
- **Brightwave launches.** 20 times normal air traffic for 48 hours adds Pub/Sub messages and Cloud Run calls, a few cents per launch, because nothing has to be sized in advance.
- **An idle node again.** The real risk is the one I already had: something left running. The budget alert stays, set to 25 x $35.
