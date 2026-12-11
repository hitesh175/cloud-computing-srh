# ADR 003: Write air events to BigQuery with a Pub/Sub subscription, not Dataflow

## Status
Accepted

Date: 2026-12-09

## Context
Brightwave's freshness target is 5 minutes, and its budget $35 per month. ADR 001 chose a Lambda architecture and flagged the streaming job as the main budget risk.

In session 7 I ran the speed layer as a Beam pipeline on Dataflow, and measured:
- Right after launch, the newest event in `live_events` was 117 seconds old: inside the target.
- About 15 minutes later, while the job replayed the Kafka log on one worker, it was 936 seconds old: well outside it. Fresh air events waited behind the backlog.
- Draining the job took 10 to 25 minutes each time.

ADR 001's cost check puts one always-on Dataflow worker at about $51 a month. In session 6 I also built a Pub/Sub BigQuery subscription that writes each message straight into `freight.air_events_raw`.

## Options considered
1. **Dataflow:** parses events, drops duplicates and windows them in flight. About $51 a month, and one slow input can delay every other event.
2. **Pub/Sub BigQuery subscription:** no code and no workers, each message lands in BigQuery within seconds. Billed at $50 per TiB, so under a cent a month for Brightwave.

## Decision
We chose **the BigQuery subscription**, because it meets the 5-minute target with nothing to run, and Dataflow alone costs more than Brightwave's budget. Parsing and removing duplicates move into BigQuery: a view, `air_events`, keeps one row per `event_id` with `QUALIFY ROW_NUMBER() OVER (PARTITION BY event_id ...) = 1`, the same rule I used for silver in session 9.

## Consequences
- **Cost:** under $0.01 a month, against about $51 for Dataflow.
- **Freshness:** seconds from webhook to table, and no backlog from other sources can hold air events back.
- **Complexity:** less to run, but the cleaning logic is SQL in a view instead of Python in a pipeline. The pipeline's unit tests don't cover it.
- **What gets harder:** no windowing or enrichment in flight. If Brightwave later needs live aggregates, or volume grows a lot, we revisit this in a new ADR.
