# Migration plan

From today's platform to the redesign, without losing data.

Today Brightwave's air events go App Engine webhook, Pub/Sub air-events, BigQuery subscription, events table, views. The raw archive sits in a single-region bucket. Terraform state lives in my Cloud Shell. The ocean side (GKE, Kafka, Dataflow) stays scaled to zero and is not part of this migration.

The rule for every phase: the old path keeps running until the new one has matched it for a week, and nothing old is deleted until then.

## Phases

| Phase | What changes | What keeps running meanwhile | How you know it worked | How you'd undo it |
|---|---|---|---|---|
| 1. Foundations (week 1) | Terraform state moves to a versioned Cloud Storage bucket. Dev and staging projects are created from the same Terraform. CI runs terraform plan on every pull request and apply only from main. | Everything. Nothing in production changes. | terraform plan against production shows no changes after the state move. A test change goes dev, staging, prod through CI. | Keep the old local state file. Point the backend back to it. |
| 2. shipper_id and the shared table (week 2) | The webhook adds shipper_id (SHP03 for Brightwave) and rejects unknown shippers. A new events table, clustered by shipper_id, is filled from the old one with every row set to SHP03. A second BigQuery subscription on the same topic writes into the new table. The views switch to the new table. | The old subscription and old table keep receiving every event. Brightwave's views read the old table until the switch. | For every day and every lane, the count of distinct event_id and the on-time percentage match between old and new tables. | Point the views back to the old table and delete the new subscription. The old table is untouched. |
| 3. Row access and the new archive (week 3) | Row access policy for SHP03 on the new table. A new dual-region archive bucket with one folder per shipper. All old archive files are copied into shipper=SHP03/. | The old archive bucket and the old subscription stay as they are. | Object count and total bytes match between old and new buckets. Querying as a test shipper returns zero Brightwave rows (the CI test from ADR 006). | Remove the policy. Keep writing to the old bucket. |
| 4. Brightwave launch path (week 3) | launch-events topic, Cloud Run notifier, restricted dataset, break-glass access. Tested in staging with a fake launch at 20 times normal traffic. | Normal Brightwave events keep the current path and the existing 3-minute alert. | In staging, a delayed launch shipment reaches the test inbox within 2 minutes. Only the five named accounts can read the restricted dataset. | Turn off the notifier. Launch events stay in the restricted topic and dataset, so nothing secret moves back into the shared table. |
| 5. Clean-up, then API and benchmark (week 4 onwards) | Old subscription, old table and old bucket deleted after a week of matching checks. Then API Gateway and the daily benchmark, and shippers 2 to 25. | The new path, now the only one. | A week of matching daily counts before anything is deleted. The benchmark shows "not enough data" until a lane has 5 shippers. | Before deletion: switch back to the old path. After deletion: rebuild from the new archive. |

## The riskiest step

Phase 2, switching from the old table to the new one. If the new subscription starts late, events could land in only one table. That's why both subscriptions run side by side for a week. Duplicates during the overlap don't matter, because the `air_events` view keeps one row per event_id (ADR 003). If anything doesn't match, the views go back to the old table in one change.

## The data

- **What moves, and how:** the events table is copied into the new clustered table with one query (CREATE TABLE AS SELECT, adding shipper_id). The raw archive is copied into the new dual-region bucket, into one folder per shipper. Pub/Sub data is not moved: it expires after 7 days, and both subscriptions read the same topic during the overlap.
- **How you check nothing was lost:** distinct event_id per day and per lane, and on-time percentage per lane, compared between old and new tables. Object count and total bytes compared between old and new buckets.
- **What you delete, and when:** the old table, old subscription and old bucket, one week after every check matches. For a departing shipper: its rows in the shared table (DELETE WHERE shipper_id = ...), its archive folder, and its API key, within 30 days of the request. Table snapshots and bucket versions expire after 30 days, so no copy outlives the deadline.

## Cost while you migrate

Old and new run side by side for about a week per phase, four weeks in total. Duplicated storage and the second subscription cost a few cents. Dev and staging add about $10 a month. The migration month costs under $15 more than normal, and nothing here needs a GKE node.
