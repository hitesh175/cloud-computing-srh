# ADR 009: A shipper API with API Gateway and Cloud Run, served from memory

## Status
Proposed

Date: 2026-12-10

## Context
Launch customer: Brightwave Electronics (SHP03). Freshness 5 minutes, $60 per shipper per month on average ($1,500 for all 25).

The brief says each shipper can pull its own shipment status and carrier reliability through an authenticated API, only ever its own, and one shipper's heavy use must not slow down the others.

Today shippers only see the ops view. The data the API needs already exists in BigQuery. The catch is cost: BigQuery bills at least 10 MB per query, so a BigQuery query per API call would cost more the more a shipper calls.

## Options considered
1. **Give shippers BigQuery access to authorised views:** no code, but shippers then write their own queries, their heavy queries share our quota, and the bill grows with their curiosity.
2. **Cloud Run with its own login and rate limits:** full control, but I would be writing authentication and quotas myself.
3. **API Gateway in front of Cloud Run:** the gateway checks each shipper's credential and enforces a quota per shipper. Cloud Run reloads a small status_latest table from BigQuery once a minute and answers calls from memory.

## Decision
We chose **option 3**. Each shipper gets its own credential, and the shipper_id is taken from that credential, never from a request parameter, so a shipper cannot ask for someone else's rows. A quota per shipper stops one heavy user from slowing the rest, and Cloud Run has a maximum instance count, so the bill has a ceiling.

Serving from memory keeps BigQuery cost flat: one query a minute per instance, whatever the number of calls.

This is marked "later" in the impact table. The ops view covers shippers until there are enough of them to want an API.

## Consequences
- **Cost:** at list price, about $5 a month for Cloud Run and about $3 for API Gateway ($3 per million calls) at 25 shippers.
- **Freshness:** status is at most a minute behind the table, plus the seconds the pipeline takes, inside 5 minutes.
- **Complexity:** a small service to deploy and monitor, credentials to issue and revoke, and a CI test that a shipper's credential never returns another shipper's rows.
- **What gets harder:** an availability promise now covers a public endpoint, so the API counts towards the 99.5%.
