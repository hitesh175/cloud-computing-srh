# Impact of the evolution brief

Launch customer: Brightwave Electronics (SHP03), air only, lanes PVG-ORD, DXB-FRA, SIN-LHR.

## Requirement by requirement

| Requirement | What it touches in today's platform | Keep, change, add or remove | Priority |
|---|---|---|---|
| 1. From one shipper to 25 | App Engine webhook, Pub/Sub air-events, BigQuery events table, reliability view, raw archive in Cloud Storage | Change: every event carries a shipper_id, checked at the webhook. One shared events table with row-level access per shipper. Raw archive split into one folder per shipper so a shipper can be deleted. Onboarding becomes one Terraform variable plus one access policy, about an hour. | now |
| 2. Cost per shipper | Billing budget and cost-estimate.md | Change: label every resource shared or per shipper. Budget alert stays at $35 x 25. Cost of the 26th shipper worked out in cost-estimate.md. | now |
| 3. Staying up | GKE cluster in one zone (ocean side, idle), raw archive in one region | Remove GKE and Kafka from the air path: Pub/Sub, App Engine, BigQuery and Cloud Run already run across zones. Change the raw archive to a dual-region bucket with turbo replication, so a region loss costs at most 15 minutes of data. | now |
| 4. A bigger team | Terraform state in my Cloud Shell, CI on GitHub Actions, one project | Change: Terraform state in a Cloud Storage bucket, dev, staging and prod projects, terraform plan on every pull request and apply only from main. Add: a runbook for each alert so anyone on call knows what to check. | now |
| 5. An API for shippers | BigQuery reliability view, nothing public today | Add: API Gateway with one API key per shipper and a quota per key, in front of Cloud Run reading a small status_latest table. A shipper only ever gets rows with its own shipper_id. | later: the ops view covers shippers until month 3, and the API has no value before there are several shippers |
| 6. A market benchmark | Reliability view | Add: a daily scheduled query writing a benchmark table. A lane is shown only when at least 5 shippers use it and none has more than 40% of its shipments. Otherwise it says "not enough data". | now: it is what the investors paid for |
| Brightwave: 20x launch bursts, delays to its team within 2 minutes | Pub/Sub, BigQuery subscription, Cloud Monitoring alert (fires after 3 minutes today) | Add: a separate launch-events topic and a Cloud Run notifier that checks each launch event against its due time and alerts Brightwave's team. Keep: Pub/Sub absorbs the 20x burst without any capacity planning. | now |
| Brightwave: launch shipments secret until launch day | BigQuery events table, ops view, our own admin access | Add: a separate BigQuery dataset only Brightwave's five named people can read. Our staff get access only through break-glass (time limited, approved and logged), for whoever is on call during an incident. | now, with one push back: an organisation admin can always grant themselves access in Google Cloud. We tell Brightwave that, and show them the audit log of every access instead. |

## Where the requirements pull against each other

- **Delete within 30 days, against a raw archive I have never changed.** The archive is what lets me rebuild anything, so I don't want to lose it. Decision: from now on the archive is written into one folder per shipper, so deleting a shipper means deleting one folder plus its rows in BigQuery (DELETE WHERE shipper_id = ...). Pub/Sub keeps messages for 7 days and then drops them, so it needs nothing. Old files written before the change are rewritten once, split by shipper, during the migration.
- **A market benchmark, against "no shipper may learn anything about another".** With two shippers on a lane, an average tells each one exactly what the other got. Decision: show a lane only when at least 5 shippers use it and none has more than 40% of its shipments. Brightwave may see "not enough data" on some lanes at first.
- **Secret launch shipments, against "anyone can be on call".** On call needs to see what is broken. Decision: break-glass access, limited to the incident and logged, and Brightwave is told afterwards who looked.
- **20x launch bursts and a 2 minute alert, against the same $35 budget.** Decision: only services that scale to zero (Pub/Sub, Cloud Run, BigQuery), so a burst costs per message and nothing sits idle waiting for the next launch.

## What I assumed

- New shippers send events by webhook or straight to Pub/Sub, like Brightwave. Kafka and the ocean path stay out of the air platform.
- "Available 99.5%" is measured on the ops view and the API, not on the dashboards inside Google.
- A launch lasts 48 hours and Brightwave tells us in advance which shipments are launch shipments.
