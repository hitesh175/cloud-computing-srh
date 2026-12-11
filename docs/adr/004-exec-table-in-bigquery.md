# ADR 004: Build the exec reliability table with scheduled BigQuery SQL

## Status
Accepted

Date: 2026-12-09

## Context
Brightwave's executives need carrier and lane reliability over time, against the target of 98% on time on every lane. Daily freshness is enough (ADR 001).

In session 8 I built the same table two ways from the same `reliability.sql`:
- **Lambda, Spark on Dataproc** over the raw archive: about 3.5 minutes for the job, plus about 4 minutes to create the cluster.
- **Kappa, a replay of the Kafka log** through the Dataflow pipeline: about 30 minutes, and it only got through half of the events before I had to cancel it.

Where both paths saw the same events, the two tables matched exactly. Brightwave's batch data is about 2 MB a month.

## Options considered
1. **Spark on Dataproc:** fast, scales to big archives, but needs a cluster created and deleted for every run, and a Spark job to maintain.
2. **Kappa replay through the streaming pipeline:** one codebase, but slow on a long log, and Kafka has to keep every event forever.
3. **Scheduled BigQuery query:** runs `reliability.sql` once a day on data already in BigQuery.

## Decision
We chose **a scheduled BigQuery query**, because at Brightwave's size Spark's cluster is overhead, and the replay was far too slow. The query is the same one Spark and the replay ran, so moving to Spark later is easy.

## Consequences
- **Cost:** $0 inside BigQuery's free tier. At list price, 30 daily runs over a few MB cost under $0.10 a month.
- **Freshness:** up to a day old, which is fine for a reliability trend.
- **Complexity:** one SQL file and a schedule. No cluster, no job code.
- **What gets harder:** if the archive grew to many GB a day, a single query would get slow and expensive, and Spark on Dataproc would become worth it again.
