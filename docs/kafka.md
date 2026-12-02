# Session 5: Kafka on GKE

## Topic while broker 1 was down
```
Topic: ocean-events	TopicId: JLKwUsKwRf6Ibm8y6Cm5lA	PartitionCount: 3	ReplicationFactor: 3	Configs: min.insync.replicas=2,retention.ms=2592000000
	Topic: ocean-events	Partition: 0	Leader: 2	Replicas: 1,2,0	Isr: 0,2	Elr: 	LastKnownElr: 
	Topic: ocean-events	Partition: 1	Leader: 2	Replicas: 2,0,1	Isr: 0,2	Elr: 	LastKnownElr: 
	Topic: ocean-events	Partition: 2	Leader: 0	Replicas: 0,1,2	Isr: 0,2	Elr: 	LastKnownElr: 
```

## ops-dashboard before the reset
```
GROUP           TOPIC           PARTITION  CURRENT-OFFSET  LOG-END-OFFSET  LAG
ops-dashboard   ocean-events    0          0               201             201
ops-dashboard   ocean-events    1          0               208             208
ops-dashboard   ocean-events    2          50              157             107
```

## ops-dashboard after the reset
```

GROUP           TOPIC           PARTITION  CURRENT-OFFSET  LOG-END-OFFSET  LAG             CONSUMER-ID     HOST            CLIENT-ID
ops-dashboard   ocean-events    0          0               319238          319238          -               -               -
ops-dashboard   ocean-events    1          0               320946          320946          -               -               -
ops-dashboard   ocean-events    2          0               320344          320344          -               -               -
```

## Where my shipment's events landed
```
LIVE-SHP06-000086
     15 Partition:2
```
All events for LIVE-SHP06-000086 landed on the same partition. The producer uses the shipment
ID as the message key, and Kafka hashes the key to pick the partition, so the same
key always goes to the same partition. That keeps one shipment's events in order;
across partitions there is no ordering.

## When a broker died
When I deleted freight-dual-1, it dropped out of the ISR of every partition, and
partitions 0 and 1 moved their leader to broker 2. The producer kept sending,
because every partition has 3 replicas and min.insync.replicas=2, so writes still
succeed with two brokers. Strimzi recreated the pod within about 25 seconds and it
rejoined the ISR.
