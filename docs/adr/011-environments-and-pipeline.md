# ADR 011: Three projects, remote Terraform state, and changes only through CI

## Status
Proposed

Date: 2026-12-10

## Context
Launch customer: Brightwave Electronics (SHP03). $60 per shipper per month on average ($1,500 for all 25).

Five engineers join. The brief asks for somewhere to test before production, no hand changes to production, Terraform included, and anyone able to handle an alert at 3 a.m.

Today there is one project. Terraform state sits in files in my Cloud Shell, so nobody else can run Terraform safely. CI (session 10) checks formatting, validation and the Python tests, but does not deploy. My alerts email only me.

## Options considered
1. **One project with dev and prod resources side by side, named apart:** cheap, but one wrong variable changes production, and IAM cannot really separate them.
2. **Three projects (dev, staging, prod) from the same Terraform, state in a Cloud Storage bucket, CI runs plan on every pull request and apply only after merge to main:** clear separation, and production is only ever changed by the pipeline.
3. **Terraform Cloud or another hosted state and runner:** works, but one more service and account to manage for a five-person team.

## Decision
We chose **option 2**. State goes in a versioned bucket with locking, so two engineers cannot apply at once, and an old state can be restored. The pipeline applies to dev and staging automatically and to production after approval. Engineers have read access to production and no write roles.

Every alert links to a short runbook in the repo: what it means, what to check first, how to undo the last change. The freshness alert from session 10 already exists, so its runbook is the first one written.

## Consequences
- **Cost:** about $10 a month for dev and staging at list price, because everything in them scales to zero.
- **Freshness:** no effect.
- **Complexity:** three sets of variables, a service account for the pipeline, and runbooks to keep current.
- **What gets harder:** a quick fix in production now takes a pull request and an approval. That is slower at 3 a.m., which is why the runbook has to say how to roll back the last deploy.
