# Session 6: air events through Pub/Sub

## Webhook
URL: https://project-410db1fc-cf1a-4d5d-a93.ey.r.appspot.com

Response to the bad (OCEAN) request:
```
HTTP/2 400 
content-type: application/json
x-cloud-trace-context: 200efcaaac71c149f4c5bcb4bacce94b;o=1
date: Wed, 02 Dec 2026 09:21:16 GMT
server: Google Frontend
content-length: 66

{"error":"mode must be AIR, got OCEAN: ocean events go to Kafka"}
```

## Duplicates (step 6)
```
messages  pubsub_message_ids  distinct_events
     401                 401              377
```
Every duplicate got its own Pub/Sub message ID, so Pub/Sub can't tell two copies
of the same event apart. Only event_id can: 401 - 377 = 24 duplicates. Pub/Sub can
also redeliver on its own (at-least-once), so consumers must deduplicate on event_id.

## Pub/Sub or Kafka for Brightwave Electronics' air events?
I would keep Pub/Sub for air events. It is fully managed and scales to zero, so a
low, bursty stream of airline webhooks costs almost nothing, while Kafka needs a
cluster running all the time. Ordering per shipment is covered by ordering keys,
which is all we need. The trade-off is replay: Pub/Sub keeps messages only for its
configured retention (7 days here) and seek works per subscription, while Kafka
keeps the full log by default. If we later need long replays across all events,
we could bridge air events into Kafka too.
