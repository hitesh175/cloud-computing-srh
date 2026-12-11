# Risks of the redesign

Launch customer: Brightwave Electronics (SHP03). The redesign puts 25 shippers on one shared pipeline (ADR 006). That keeps cost near $1 per shipper, but it also means one mistake can reach every shipper at once. These are the risks I see, how bad each would be, and what I do about it.

Impact: High means a broken promise to shippers (data seen by the wrong shipper, data lost, a target missed). Medium means a target at risk or extra cost. Low means extra work for us.

| Risk | Impact | Likelihood | What reduces it | Where |
|---|---|---|---|---|
| A wrong row access policy shows one shipper's rows to another | High | Low | Policies are created only by Terraform, never by hand. A CI test queries as a test shipper and fails if any other shipper's row comes back. | ADR 006 |
| An event is stamped with the wrong shipper_id and lands in another shipper's data | High | Low | The webhook takes shipper_id from the shipper's credential, not from the event itself, and rejects unknown shippers. | ADR 006 |
| One shipper's burst or bad events slow down everyone, because the pipeline is shared | Medium | Medium | Pub/Sub and BigQuery scale on their own. Bad messages go to the dead-letter topic. The API has a quota per shipper. | ADR 006, 009 |
| The launch notifier stops running and a late launch shipment goes unnoticed | High | Low | An alert fires if the notifier hasn't run for 3 minutes. Every launch is rehearsed in staging with fake traffic at 20 times normal. | ADR 008 |
| Someone at our company looks at secret launch shipments | High | Low | No standing access. Break-glass access is time-limited, approved by a second person and logged, and Brightwave gets the log. An organisation admin can still grant themselves access, and Brightwave is told so. | ADR 008 |
| A lane in the benchmark drops from 5 shippers to 4, and comparing days gives away a shipper | Medium | Low | The lane disappears the same day it fails the rule, and only today's benchmark is shown, never the change from yesterday. | ADR 010 |
| A departing shipper's data survives somewhere past 30 days | High | Medium | Only made-up test data in dev and staging. Table snapshots and old archive versions expire after 30 days. Deleting a shipper follows one checklist: rows, archive folder, API key. | impact.md |
| Recovering from a region loss takes longer than the estimated 2 hours | Medium | Medium | The recovery runbook is tested in staging once a quarter. A recovery nobody has tried is only a guess. | ADR 007 |
| Events are lost while switching to the new shared table | High | Low | Old and new subscriptions run side by side for a week, and daily counts of distinct events must match before anything old is deleted. | migration-plan.md |
| Spend creeps up: traffic grows faster than planned, or something is left running like my idle GKE node | Medium | Medium | Budget alert at $1,500 a month, every resource labelled shared or per shipper, nothing always-on in the air path. | cost-estimate.md |
| A bad change reaches production at 3 a.m. | Medium | Medium | Production only changes through CI after approval, and every alert's runbook says how to roll back the last deploy. | ADR 011 |
| Everything runs on Google managed services, so moving to another cloud later would be a rebuild | Low | Low | Accepted. The logic sits in SQL and small Python services, which move more easily than the infrastructure. | ADR 002, 003 |

## The biggest one

The shared table is both the cheapest choice and the riskiest one. In a design with one project per shipper, a mistake stays with one shipper. Here a single wrong policy could expose everyone. I accept that because the alternative costs 25 copies of everything (ADR 006), and I put the protection where the mistake would happen: policies only through Terraform, and a CI test that fails the build if one shipper can ever see another's rows.
