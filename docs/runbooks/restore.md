# Restoring the database

Restore always goes into a new cluster. The old one is left alone until you have checked the new one.

Run the rehearsal first; it is the same steps: `scripts/restore-test.sh` (local).

1. Pick the target time, if any. Edit `recovery/<env>/orders-db-restored.yaml` and add under `bootstrap.recovery`:
   ```yaml
   recoveryTarget:
     targetTime: "2026-11-30 10:15:00+00"
   ```
   Leave it out to recover to the end of the archived WAL.
2. On AWS, replace the `REPLACE-` values (role ARN from `tofu output`, bucket name).
3. Apply it.
   ```bash
   kubectl apply -k recovery/local        # or recovery/aws-dev
   kubectl -n orders wait cluster/orders-db-restored --for=condition=Ready --timeout=600s
   ```
4. Check the data.
   ```bash
   kubectl -n orders exec <restored-primary> -c postgres -- psql -U postgres -d orders -c "SELECT count(*), max(created_at) FROM orders"
   ```
5. Cut over. Either point the API at the new cluster's `-app` secret and `-rw` service in Git, or, to keep the name `orders-db`, delete the damaged cluster and move the recovery spec into `apps/base/orders-db/cluster.yaml`. Commit it; Flux applies it.
6. Delete `orders-db-restored` when you no longer need it, and take a fresh backup of the new primary.

Recovery time depends on base backup size plus WAL to replay. The lab database is tiny, so its restore time says nothing about a real one. Measure yours.
