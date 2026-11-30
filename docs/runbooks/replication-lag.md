# PostgresReplicationLagHigh

A replica is more than 30 seconds behind for 5 minutes.

1. Which replica, and how far behind.
   ```bash
   kubectl -n orders exec <primary-pod> -c postgres -- psql -U postgres -c \
     "SELECT application_name, state, replay_lag, write_lag FROM pg_stat_replication"
   ```
2. A long transaction or heavy write burst on the primary is the usual cause. Look for it:
   ```bash
   kubectl -n orders exec <primary-pod> -c postgres -- psql -U postgres -c \
     "SELECT pid, now() - xact_start AS age, state, left(query, 80) FROM pg_stat_activity WHERE xact_start IS NOT NULL ORDER BY age DESC LIMIT 5"
   ```
3. If the replica is CPU or IO starved, check node pressure: `kubectl top node`, and the replica's pod events.
4. Do not fail over to a lagging replica; you lose the unreplicated writes. If lag keeps growing, rebuild the replica (delete its pod and PVC).
