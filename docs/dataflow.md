# Session 7: the speed layer on Dataflow

## What the pipeline does
1. **Read**: ocean events come from Kafka on GKE, air events from the `air-events-dataflow` Pub/Sub subscription. Both streams are merged into one.
2. **Archive**: every raw message, bad ones and duplicates included, is written as files to `gs://<project>-raw/events/`, grouped into 5-minute windows of arrival time. That's the lake copy, kept exactly as it came in.
3. **Parse**: each message is turned into an event. Broken JSON, missing or empty required fields and unknown event types become `None` and are dropped, so one bad line can't stall the job.
4. **Dedupe**: events are keyed by `event_id`, and any copy seen again within 10 minutes is dropped.
5. **Event time**: each event gets the timestamp of when it happened (`event_time`), not when it arrived.
6. **live_events**: every good, unique event is written to BigQuery. The `live_status` view shows the latest event per shipment.
7. **Departures per port**: `DEPARTED` events go into 5-minute fixed windows of event time and are counted per port. A window is written to `departures_by_port` only once the watermark has passed its end.

## Freshness
Brightwave's target is 5 minutes (300 seconds).

- Right after launch, `seconds_behind` on `live_events` was **117 seconds**: within the target.
- About 15 minutes later, while the job was replaying the Kafka log from the beginning (about a week of ocean events) on one `e2-standard-2` worker, it rose to **936 seconds**: well over the target. New air events had to wait behind the backlog, and `departures_by_port` stayed empty because the watermark was held back too.

## What I would change for Brightwave
I would not let the live job replay the whole Kafka log when it starts. For the speed layer I'd set `auto.offset.reset` to `latest`, so a new job starts with fresh events and meets the 5-minute target straight away. Replays belong in a separate batch or reprocessing job that reads the archive in the bucket, so the live tables stay fresh while history is rebuilt. Cost is the other open question: one always-on worker is about $51 a month (ADR 001), over Brightwave's $35 budget, so for air events a Pub/Sub BigQuery subscription is still the cheaper live path.
