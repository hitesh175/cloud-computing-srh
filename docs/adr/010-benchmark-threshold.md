# ADR 010: Show a lane benchmark only with at least 5 shippers and none over 40%

## Status
Proposed

Date: 2026-12-10

## Context
Launch customer: Brightwave Electronics (SHP03), lanes PVG-ORD, DXB-FRA, SIN-LHR.

The market benchmark is what the investors paid for: every shipper sees how its carriers perform against the average across all shippers on the same lanes, refreshed daily. No shipper may learn anything about another. With two shippers on a lane, the average and your own number together give away the other shipper's exactly. One very large shipper has the same effect, because the average is mostly that shipper.

## Options considered
1. **Show every lane's average:** simple, but leaks with one or two shippers on a lane.
2. **Hide lanes with fewer than 3 shippers:** better, but with 3 shippers two of them comparing notes learn the third, and a dominant shipper still shows through.
3. **Show a lane only when at least 5 shippers use it and none has more than 40% of its shipments:** the usual minimum-count rule plus a dominance rule.
4. **Add random noise to each average:** strong guarantees in theory, but hard to explain to a shipper and still needs a minimum count to be useful.

## Decision
We chose **option 3**. A daily scheduled query computes on-time percentage per carrier and lane across all shippers, then keeps only lanes that pass both rules. A lane that fails shows "not enough data". Each shipper's own numbers sit next to the benchmark, read through the same row access policies as ADR 006.

## Consequences
- **Cost:** one daily query over the shared events table, a few cents a month.
- **Freshness:** daily, as the brief asks. It is not part of the 5-minute target.
- **Complexity:** the two rules live in one SQL query, with a test that runs it on a lane with 4 shippers and checks nothing comes out.
- **What gets harder:** early on, with few shippers per lane, many lanes will show "not enough data", including possibly Brightwave's. Sales has to know that before promising the benchmark.
