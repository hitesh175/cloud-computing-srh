# Freight platform for Brightwave Electronics (SHP03)

My version of the course's freight analytics platform, built in my own Google Cloud project for the launch customer Brightwave Electronics. Brightwave flies new devices by air for launch days announced months ahead, so a late flight has to be caught fast.

| Target | Value | Where I check it |
|---|---|---|
| Freshness | 5 minutes | [Session 7 measurements](docs/dataflow.md), freshness alert below |
| Reliability | 98% on time on every lane | [docs/metrics.md](docs/metrics.md): all three lanes 100% |
| Budget | $120 per month (was $35 until 11 December) | [docs/cost-estimate.md](docs/cost-estimate.md), budget alert below |

## Redesign for 25 shippers

![Version 2](docs/architecture/v2.svg)

Impact: [docs/redesign/impact.md](docs/redesign/impact.md) · Migration: [docs/redesign/migration-plan.md](docs/redesign/migration-plan.md) · ADR 006: [docs/adr/006-multi-tenancy-shared-table.md](docs/adr/006-multi-tenancy-shared-table.md)

## Architecture

Brightwave ships only by air, on three lanes (PVG → ORD, DXB → FRA, SIN → LHR). Its platform is a Lambda architecture: a speed layer for live shipment events, and a daily batch layer for rates, bookings and schedules ([ADR 001](docs/adr/001-processing-pattern.md)).

```mermaid
flowchart LR
  subgraph speed["Speed layer: live, 5-minute freshness"]
    air["Airline webhook"] --> ae["App Engine<br/>checks each event"] --> ps["Pub/Sub<br/>air-events"] --> sub["BigQuery subscription"] --> live["BigQuery<br/>air_events_raw / live views"] --> ops["Ops view"]
  end
  subgraph batch["Batch layer: daily"]
    files["Rate, booking and<br/>schedule files"] --> gcs["Cloud Storage<br/>raw bucket"] --> bq["BigQuery<br/>freight dataset"] --> exec["Exec view<br/>reliability per lane"]
  end
  ps -.-> alert["Cloud Monitoring<br/>freshness alert"]
```

The full design, with what I removed from the course reference and why, is in [docs/architecture/platform.md](docs/architecture/platform.md).

In the workshops I also built the ocean side of the platform: Kafka on GKE, a Dataflow streaming pipeline and a Spark batch job on Dataproc. Brightwave doesn't need it, because it has no ocean shipments, and it would cost about $277 a month at list price against a $120 budget ([cost estimate](docs/cost-estimate.md)). I keep it switched off, and document it below for ocean shippers.

## How I hear that it has stopped being fresh

If air events stop being read, Cloud Monitoring emails me when the oldest unread event in the `air-events-dataflow` subscription is older than 3 minutes, two minutes before Brightwave's 5-minute freshness target breaks. A budget alert emails me at 50% and 90% of $120 a month, and when spend is on track to pass it. Both are in `sessions/10-production-readiness-and-project-lab/starter`. I tested the freshness alert: it fired when an unread test event reached 258 seconds.

## Deploy it from scratch

Everything is in Terraform except where noted. Each folder needs its own `terraform.tfvars` (copy `terraform.tfvars.example` and set `project_id`).

### Brightwave's platform (air only), in this order

1. `sessions/01-cloud-architecture-and-gcp-fundamentals/starter`: `terraform apply` creates the raw bucket.
2. `sessions/02-storing-data-in-the-cloud/starter`: `terraform apply` creates the `freight` dataset and batch tables, then `./load.sh` loads the daily files.
3. `sessions/06-pub-sub-and-app-engine/starter`: `terraform apply` creates the `air-events` topic, the dead-letter topic and the BigQuery subscription. Then, by hand once: `gcloud app create --region=europe-west3` (an App Engine app can't be created twice or moved, so I keep it out of Terraform), and `gcloud app deploy` from `starter/app` for the webhook.
4. `sessions/10-production-readiness-and-project-lab/starter`: `terraform apply` creates the freshness alert, the dashboard and the budget.

### The ocean side (optional, not used by Brightwave)

5. `sessions/04-docker-and-kubernetes-on-gke/starter`: `terraform apply` for the GKE cluster and Artifact Registry, then build and push the generator image.
6. `sessions/05-kafka-on-gke/starter`: `./install-strimzi.sh`, then `kubectl apply` the Kafka cluster, topic and producer.
7. `sessions/07-dataflow/starter`: `terraform apply`, `kafka/open-kafka-to-vpc.sh`, then `pipeline/run-on-dataflow.sh`.
8. `sessions/08-spark-on-dataproc/starter`: `terraform apply`, create the Dataproc cluster, then `./run-batch.sh`.

CI on GitHub Actions checks every push and pull request: Terraform formatting and validation, and the Python tests ([ci.yml](.github/workflows/ci.yml)).

## Switch it off

The air path scales to zero on its own: App Engine, Pub/Sub and BigQuery cost nothing when no events arrive. For the ocean side:

```bash
gcloud dataflow jobs drain <job-id> --region europe-west3
gcloud dataproc clusters delete freight-spark --region europe-west3
cd sessions/04-docker-and-kubernetes-on-gke/starter && terraform apply -var node_count=0
gcloud compute instances list        # should be empty
```

## Documents

- [Report](docs/report.md)
- ADRs: [001 Lambda architecture](docs/adr/001-processing-pattern.md) · [002 Pub/Sub, not Kafka](docs/adr/002-pubsub-not-kafka.md) · [003 BigQuery subscription, not Dataflow](docs/adr/003-bigquery-subscription-not-dataflow.md) · [004 Exec table in BigQuery](docs/adr/004-exec-table-in-bigquery.md) · [005 BigQuery, not a lakehouse](docs/adr/005-bigquery-not-lakehouse.md) · [006 One shared table for 25 shippers](docs/adr/006-multi-tenancy-shared-table.md) · [007 Staying up](docs/adr/007-staying-up-managed-services.md) · [008 Launch path](docs/adr/008-brightwave-launch-path.md) · [009 Shipper API](docs/adr/009-shipper-api.md) · [010 Benchmark rule](docs/adr/010-benchmark-threshold.md) · [011 Environments and CI](docs/adr/011-environments-and-pipeline.md)
- Redesign: [v2 diagram](docs/architecture/v2.svg) · [Impact](docs/redesign/impact.md) · [Migration plan](docs/redesign/migration-plan.md) · [Risks](docs/redesign/risks.md)
- [Architecture](docs/architecture/platform.md) · [Reliability per lane](docs/metrics.md) · [Cost estimate](docs/cost-estimate.md)
- Workshop write-ups: [Kubernetes](docs/kubernetes.md) · [Kafka](docs/kafka.md) · [Pub/Sub](docs/pubsub.md) · [Dataflow](docs/dataflow.md) · [Lambda vs Kappa](docs/lambda-vs-kappa.md) · [Week 3 and the lakehouse](docs/week-3.md)

---

*Below: the course README this fork started from.*

# Cloud Computing and Data Architectures — SRH Hamburg, Winter 2026

Over five weeks you build a freight-analytics data platform on Google Cloud, layer by layer, then redesign it and defend it at an architecture board.

Sessions run 16:30–19:00 in seminar room 1.4.

## Start here
1. Read the [course overview](COURSE_OVERVIEW.md)
2. [Set up Google Cloud](setup/gcp.md)
3. [Set up Databricks Free Edition](setup/databricks.md)
4. Fork this repo in session 3: your fork holds your own project, and it's what you hand in.

## Schedule
| # | Date | Session |
|---|---|---|
| 01 | 2026-11-16 | [Cloud architecture and GCP fundamentals](sessions/01-cloud-architecture-and-gcp-fundamentals) |
| 02 | 2026-11-18 | [Storing data in the cloud](sessions/02-storing-data-in-the-cloud) |
| 03 | 2026-11-20 | [Batch, streams and architecture patterns](sessions/03-batch-streams-and-architecture-patterns) |
| 04 | 2026-11-23 | [Docker and Kubernetes on GKE](sessions/04-docker-and-kubernetes-on-gke) |
| 05 | 2026-11-25 | [Kafka on GKE](sessions/05-kafka-on-gke) |
| 06 | 2026-11-30 | [Pub/Sub and App Engine](sessions/06-pub-sub-and-app-engine) |
| 07 | 2026-12-02 | [Dataflow](sessions/07-dataflow) |
| 08 | 2026-12-03 | [Spark on Dataproc](sessions/08-spark-on-dataproc) |
| 09 | 2026-12-04 | [Databricks](sessions/09-databricks) |
| 10 | 2026-12-09 | [Production readiness and project lab](sessions/10-production-readiness-and-project-lab) |
| 11 | 2026-12-10 | [Evolution brief](sessions/11-evolution-brief) |
| 12 | 2026-12-11 | [Redesign lab](sessions/12-redesign-lab) |
| 13 | 2026-12-14 | [Architecture board: shippers 1-3](sessions/13-architecture-board-shippers-1-3) |
| 14 | 2026-12-16 | [Architecture board: shippers 4-6](sessions/14-architecture-board-shippers-4-6) |
| 15 | 2026-12-18 | [Architecture board: shipper 7, then recap and AI foundations](sessions/15-recap-and-ai-foundations) |

## Repo layout
- `setup/` — account setup guides
- `sessions/` — one folder per session: slides, workshop, starter code, notes
- `project/` — brief, report template, marking criteria
- `architecture/` — reference architecture
- `event-generator/` — the shipment event generator used from session 2
