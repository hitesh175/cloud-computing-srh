# Report: Brightwave Electronics (SHP03)

## 1. Architecture and why

Brightwave flies new devices to market for launch days announced months ahead. It ships only by air, on three lanes: PVG to ORD, DXB to FRA and SIN to LHR. Its targets are freshness 5 minutes, 98% on time on every lane, and a budget of $35 a month.

The data is small (a few MB of events and about 2 MB of daily files a month) and arrives in two forms: tracking events as a stream, and rates, bookings and schedules as daily files. Only the events need to be fresh.

So the platform is a Lambda architecture (ADR 001):

- Speed layer: airlines call an App Engine webhook, which rejects anything that isn't an air event and publishes to the Pub/Sub topic `air-events`. A BigQuery subscription writes each message into the `air_events_raw` table as it arrives. Pub/Sub can deliver the same event twice, so the view `air_events` keeps one copy of each event, and the ops view reads from it.
- Batch layer: daily files land in a Cloud Storage bucket and `load.sh` loads them into the `freight` dataset. `delay_per_lane.sql` joins bookings to schedules to check the 98% target per lane. A scheduled query rebuilds the exec table every morning: on-time share per carrier and day, the same logic as `reliability.sql` (ADR 004).
- Watching it: an alert when the oldest unread event passes 3 minutes, a budget alert at 50% and 90% of $35, and a late-flight query every 5 minutes (designed in ADR 001).

Everything except the App Engine app is in Terraform, and GitHub Actions checks it on every push. Diagram: `docs/architecture/platform.md`.

## 2. Service choices and trade-offs

I built the full course platform, ocean side included, then compared each piece with a lighter option against Brightwave's targets.

| Decision | Kept | Rejected | Why (evidence) |
|---|---|---|---|
| Broker (ADR 002) | Pub/Sub | Kafka on GKE with Strimzi | A GKE node running all month costs about $125, over three times the budget. Pub/Sub cost under a cent. Ordering keys keep each shipment's events in order, which is all Brightwave needs. |
| Into BigQuery (ADR 003) | BigQuery subscription plus a view that drops duplicate events | Dataflow | One always-on Dataflow worker is about $51 a month. The subscription has no code and no workers. Removing duplicates moves into SQL: `QUALIFY ROW_NUMBER() OVER (PARTITION BY event_id ...) = 1`. |
| Pattern (ADR 001) | Lambda | Kappa | Only events need 5-minute freshness. My replay of the Kafka log was far too slow to be the only way to rebuild a table (section 3). |
| Exec table (ADR 004) | Scheduled BigQuery query | Spark on Dataproc | Spark rebuilt the table in 3.5 minutes, plus 4 minutes to create the cluster. Brightwave's own data is a few MB a month, so the cluster is pure overhead. It's the same SQL, so moving back is easy. |
| Analytics (ADR 005) | BigQuery only | Databricks lakehouse | Brightwave has no workload BigQuery can't serve. Databricks adds a second platform with its own compute, permissions and bill. |

What these choices cost me: Kafka keeps the whole log, but Pub/Sub, which I use, only lets me replay the last 7 days, so older history comes from the raw archive. If the data grew to terabytes I would bring back Spark on Dataproc, and if Brightwave wanted machine learning at scale, Databricks would start to earn its cost.

## 3. What I tried, what failed, what I changed

The billing outage. On 25 November my billing account was suspended for review and the GKE cluster went into an ERROR state. When billing came back, the cluster recovered and kept a node running for about five days with nobody using it: €27.78 of my €30 spend after free tier. Since then I scale the node to zero after every session, and the budget alert I added fired on 9 December.

The Kappa replay. Because the cluster ran that week, my Kafka log grew to about 970,000 ocean events. Replaying it through the Dataflow pipeline got through 123,505 of 251,391 events in 30 minutes before I cancelled it. The Spark job rebuilt the same table from the archive in about 3.5 minutes. Where both saw the same days (25 and 26 November), the tables matched exactly for every carrier. This is why the exec table is batch (ADR 004).

Freshness on Dataflow. Right after launch the live table was 117 seconds behind, inside the target. Fifteen minutes later, while the job replayed the Kafka log from offset 0, it was 936 seconds behind: new air events waited behind a week of ocean backlog. One slow input could break Brightwave's target. Together with the cost, that moved the air path to the BigQuery subscription (ADR 003).

Duplicates: Pub/Sub delivered 401 messages but only 377 distinct events, so the `air_events` view keeps one row per `event_id`. CI also went red once because I hadn't committed `transforms.py`.

## 4. Meeting the targets

| Target | Result | Evidence |
|---|---|---|
| Freshness, 5 minutes | The subscription writes each event as it arrives, with no workers to fall behind. If reading stops, the alert fires at 3 minutes, two minutes before the target breaks. | Alert tested: fired when a test event was 258 seconds old, cleared after a seek. On Dataflow: 117 s normally, 936 s during a replay. |
| Reliability, 98% on every lane | All three lanes 100% on time in October 2026: DXB to FRA 58 shipments, PVG to ORD 70, SIN to LHR 61. Average delays 0.7 to 1.8 hours. | `docs/metrics.md`. All four carriers were 100% on time. |
| Budget, $35 a month | The air-only platform costs under $1 a month for a full month in production. The full workshop platform would cost about $185, mostly the GKE node and the Dataflow worker. | `docs/cost-estimate.md`. My real bill: €65.98 usage, €30.00 after free tier, almost all of it the ocean side. |

Reliability isn't Brightwave's problem today. The weak spot was my own bill: the platform I ran in the course cost more than Brightwave would pay, and it took an idle node to make me cut it down.

## 5. The redesign

The evolution brief turns the platform into a product for 25 shippers. Brightwave adds 20 times normal traffic around each launch, with delays reaching its team within 2 minutes, and launch shipments only five named people may see. The v2 diagram (`docs/architecture/v2.svg`) marks what I keep, change and add.

| Requirement | What I change | ADR | Priority |
|---|---|---|---|
| 25 shippers, own data only, delete in 30 days | Shared table with `shipper_id` and a row access policy each. Archive in one folder per shipper. | 006 | now |
| Staying up: 99.5%, survive a zone, lose under an hour of data | Managed regional services, no single-zone GKE. Dual-region archive (15 minutes behind). About 2 hours to recover in europe-west4. | 007 | now |
| Bigger team | Dev, staging and prod. Terraform state in a bucket, changes only through CI, a runbook per alert. | 011 | now |
| API for shippers | API Gateway with a quota per shipper, Cloud Run serving a status table from memory. | 009 | later |
| Market benchmark | Daily query. A lane shows only with at least 5 shippers and none over 40%. | 010 | now |
| Brightwave: bursts, 2-minute alerts, secret launches | Separate launch topic and dataset, a notifier every minute, logged break-glass access for on call. | 008 | now |

The API waits until there are enough shippers to want one. I push back on one point: an organisation admin can always grant themselves access, so Brightwave gets the audit log rather than a promise that nobody can look.

Where requirements pull against each other: deleting a shipper within 30 days against an archive I never changed, so the archive is split by shipper, and the benchmark against privacy, so some lanes show "not enough data" at first. The rest are in `docs/redesign/impact.md`.

Cost. At 25 shippers the redesign costs about $26 a month, about $1.05 per shipper, against the $35 average. Without free tiers it would be about $60, or $2.40 per shipper. The 26th shipper adds about $0.25 a month and an hour of Terraform work.

Migration (`docs/redesign/migration-plan.md`). Five phases over about four weeks. The old path keeps running until the new one has matched it for a week (distinct `event_id` per day and lane, and on-time share). The riskiest step is the switch to the shared table: both subscriptions run side by side, the `air_events` view drops the duplicate copies, and rollback is pointing the views back at the old table.

I assumed new shippers send events by webhook or Pub/Sub, not Kafka, and that Brightwave flags launch shipments in advance.
