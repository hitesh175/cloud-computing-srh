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
