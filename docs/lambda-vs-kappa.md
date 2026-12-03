# Session 8: one table, two ways

The executive table: carrier reliability per day, meaning of the ocean shipments that arrived, how many reported a delay. The same `reliability.sql` built it twice: Spark over the raw archive (Lambda), and BigQuery over a replay of the Kafka log (Kappa).

| | Lambda: batch job | Kappa: replay |
| --- | --- | --- |
| How long to rebuild the table? | About 3.5 minutes for the Spark job (742 vCPU-seconds), plus about 4 minutes to create the cluster. It read the whole archive. | About 30 minutes, and it only got through 123,505 of the 251,391 ocean events in the archive's range (about half) before I had to cancel it. Roughly 100 to 200 events a second on one worker. |
| What does it cost to run? | One `e2-standard-4` Dataproc node for about 15 minutes, a few cents. | One `e2-standard-2` Dataflow worker for about 30 minutes, plus the GKE node that has to run Kafka the whole time, a few cents for half a rebuild. |
| How much code to maintain? | `reliability.sql`, a 50-line Spark job, and the cluster setup. | `reliability.sql` and the Session 7 pipeline we already run. Nothing extra. |
| Do the tables match? | Yes, where both saw the same events: Nov 25 and Nov 26 match exactly for every carrier. Nov 27 is partial on the stream side and Nov 28 is missing. | |

## Did they match?
For Nov 25 and Nov 26, `compare.sql` shows identical counts and on-time shares for all six carriers. The query is the same, so equal input gives an equal table. The differences come only from the replay not finishing. On Nov 27 the stream side has about half the shipments (for example ATL 1,906 against 3,562), so its on-time shares are computed from a different subset. Nov 28 has no stream rows at all.

Neither table covers the whole Kafka log. To fit the session, I drained the live job at about 84,000 events per partition (of about 324,000), so the archive and the batch table cover roughly Nov 25 to part of Nov 28. The replay was cancelled at about half of that range.

My Kafka log is large (about 970,000 ocean events) because the cluster ran for a week after a billing outage. That made the replay the slow part, and it is a fair picture of what Kappa costs when the log is long.

## Which I would keep for Brightwave
I would keep the Lambda batch path for this table. Brightwave's executives need a monthly reliability trend, not minute-level freshness, so a daily batch job over the archive is enough. It rebuilt the table in a few minutes, while the replay needed half an hour for half the events. It also doesn't depend on Kafka keeping every event forever, and Kafka would have to run all the time just to make a rebuild possible. That fits ADR 001, where we chose Lambda because rates, bookings and schedules already arrive as daily files. The price is one extra piece of code, the Spark job, but it is small, and the query itself is shared with the streaming side.
