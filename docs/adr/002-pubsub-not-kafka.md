# ADR 002: Use Pub/Sub, not Kafka, for Brightwave's air events

## Status
Accepted

Date: 2026-12-09

## Context
Launch customer: Brightwave Electronics (SHP03), air only, three lanes. Targets: freshness 5 minutes, reliability 98% on time on every lane, budget $35 per month.

Air events arrive from airlines as webhooks, one at a time, a few MB a month. In the workshops I built both brokers: Kafka on GKE with Strimzi (session 5), and an App Engine webhook publishing to Pub/Sub (session 6).

What I measured:
- Kafka needs a GKE node running all month. My cost estimate puts the node and its disks at about $125 a month, over three times Brightwave's whole budget.
- After a billing outage the GKE cluster went into an ERROR state and needed a repair, and while I wasn't watching it the node ran idle for five days (most of my €30 spend).
- Pub/Sub, BigQuery and Cloud Storage together cost about three cents over the course.
- Duplicates: of 401 messages Pub/Sub delivered in session 6, only 377 were distinct events. Pub/Sub delivers at least once, so duplicates must be handled downstream by `event_id`.

## Options considered
1. **Kafka on GKE:** keeps the full log for replay (sessions 5 and 8), partitions keep each shipment in order, but needs a cluster and a node running all the time, and someone to look after it.
2. **Pub/Sub:** fully managed, scales to zero, ordering keys keep each shipment's events in order, seek replays a subscription within its retention (7 days).

## Decision
We chose **Pub/Sub**, because Brightwave's volume is tiny and bursty, and an always-on Kafka cluster costs more than its whole budget for no benefit it would use. Ordering per shipment is all Brightwave needs, and ordering keys give it.

## Consequences
- **Cost:** under $0.01 a month for Pub/Sub, against about $125 for a Kafka node.
- **Freshness:** events are in Pub/Sub within a second of the webhook call.
- **Complexity:** nothing to patch or scale. Whatever reads the events must drop duplicate copies by `event_id`.
- **What gets harder:** replay only goes back as far as the subscription's retention, 7 days, not the whole history. Longer history has to come from the raw archive in Cloud Storage instead.
