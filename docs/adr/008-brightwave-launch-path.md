# ADR 008: A separate restricted path for Brightwave's launch shipments

## Status
Proposed

Date: 2026-12-10

## Context
Launch customer: Brightwave Electronics (SHP03). Brightwave's two new requirements:
- for 48 hours around each launch, air traffic is 20 times normal, and a delay on a launch lane must reach its team within 2 minutes;
- launch shipments are secret until launch day. Only five named people at Brightwave may see them, and nobody at our company, except whoever is on call when something goes wrong.

Today my only delay warning is the freshness alert, which fires after 3 minutes and goes to me, not to Brightwave. The shared events table from ADR 006 is readable by our own team, so it cannot hold launch shipments.

A delay is often the absence of an event: the flight should have departed and nothing arrived. So the check has to run on a clock, not only when an event comes in.

## Options considered
1. **Keep launch shipments in the shared table and hide them with a row access policy:** one pipeline, but anyone with admin rights on the table can see them, and they land in our shared views and backups.
2. **A separate launch-events topic and BigQuery dataset in the same project, readable only by Brightwave's five people, with break-glass access for on call:** our staff have no standing access.
3. **A separate Google Cloud project for launch data:** cleaner IAM boundary, but a second project to run, monitor and deploy to, for three lanes.

## Decision
We chose **option 2**. The webhook routes any shipment Brightwave flags as a launch shipment to the launch-events topic, which writes to the restricted dataset. A Cloud Run notifier runs every minute during a launch window, compares each launch shipment's expected milestones with what has arrived, and emails and messages Brightwave's team when one is overdue. Checking every minute leaves a minute for delivery inside the 2-minute target.

On call gets access only through Privileged Access Manager: time-limited, approved by a second person, and logged. Brightwave sees the log.

I push back on one point: an organisation admin in Google Cloud can always grant themselves access. Option 3 does not change that either. I tell Brightwave this and give them the audit log instead of a promise.

## Consequences
- **Cost:** a few cents per launch. A query every minute for 48 hours is about 2,900 queries at the 10 MB minimum, about 29 GB, roughly $0.20 at list price. Pub/Sub absorbs the 20x burst with no sizing.
- **Freshness:** a launch delay reaches Brightwave in about 1 to 2 minutes, against the 2-minute target.
- **Complexity:** a second topic, a dataset with its own permissions, a notifier, and a break-glass approval flow.
- **What gets harder:** launch shipments are missing from the shared reliability views until launch day, so Brightwave's on-time numbers have to be merged after each launch.
