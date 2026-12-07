# Week 3: Lambda, Kappa and a lakehouse

## Both versions run
**Lambda.** The speed layer is the Session 7 Beam pipeline on Dataflow: ocean events from Kafka on GKE and air events from Pub/Sub, archived raw to Cloud Storage and written deduplicated to `freight.live_events`. The batch layer is the Session 8 Spark job on Dataproc, which reads the raw archive and builds `freight.carrier_reliability_batch` with `reliability.sql`.

**Kappa.** No batch job. The same Session 7 pipeline replays the whole Kafka log from offset 0 as a new consumer group into `freight.replay_events`, and BigQuery runs the same `reliability.sql` over it to build `freight.carrier_reliability_stream`.

Both work. The batch job rebuilt the table from the archive in about 3.5 minutes. The replay only got through about half of the archive's range in 30 minutes before I cancelled it, because my Kafka log holds about 970,000 events after the cluster ran for a week.

## What the comparison showed
Where both paths saw the same events (Nov 25 and Nov 26), batch and stream match exactly for every carrier: same query, same input, same answer. Nov 27 is only partly in the stream table and Nov 28 not at all, because the replay was cancelled.

## What today's gold table adds
In Databricks I refined the same archive into bronze (249,814 raw messages), silver (249,695 events, one per `event_id`) and gold. The only rows silver dropped were 119 duplicates; every message had all the fields gold needs. My archive has no partner-feed events, because they sit at the end of the Kafka log, after the point where I stopped the live job.

Gold matches the batch table exactly for all four days, since both read the full archive with the same query. It's the one I would show Brightwave's executives: complete, cleaned and versioned. Time travel let me overwrite silver by mistake (48,394 rows) and restore version 1 (249,695 rows) without reloading anything.

A first model in MLflow: knowing only the lane, a logistic regression just predicted "on time" every time (accuracy 0.554, the same as the always-on-time baseline). Adding the carrier raised it to 0.741 (balanced accuracy 0.744). That is useful to a shipper choosing a carrier at booking time, less so to ops watching ships already at sea.

## Would a lakehouse fit Brightwave?
Not as the main platform today. Brightwave's data is small (a few MB a month), its budget is $35 a month, and everything it needs already works in BigQuery: the live table, the reliability table and the views. Databricks would add a second platform, a second set of permissions and its own compute to pay for, with nothing Brightwave can't already do in BigQuery.

It would start to fit if Brightwave wanted to do more machine learning, like the carrier-delay model, at scale: Delta's history, notebooks and MLflow tracking come together in one place there. Even then I would keep BigQuery for reporting and only move the model work to a lakehouse.
