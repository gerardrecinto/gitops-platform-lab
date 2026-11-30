# PostgresInstanceDown

An instance has stopped reporting (`cnpg_collector_up == 0` for 2 minutes).

1. See what the operator thinks.
   ```bash
   kubectl -n orders get cluster orders-db
   kubectl -n orders get pods -l cnpg.io/cluster=orders-db -o wide
   ```
2. If the pod is not Running, read why.
   ```bash
   kubectl -n orders describe pod <pod>
   kubectl -n orders logs <pod> -c postgres --previous
   ```
   Common causes: node loss (the pod reschedules by itself), `OOMKilled` (raise `resources.limits.memory` in `apps/base/orders-db/cluster.yaml`), a full volume (see below).
3. If it was the primary, the operator promotes a replica on its own. Confirm with `kubectl -n orders get cluster orders-db -o jsonpath='{.status.currentPrimary}'`. The API keeps serving through the `orders-db-rw` service.
4. Full volume: `kubectl -n orders exec <pod> -c postgres -- df -h /var/lib/postgresql/data`. Grow `spec.storage.size` in Git (the `gp3` class allows expansion). Do not edit the PVC by hand; Flux will revert it.
5. If a replica will not rejoin, delete its pod and PVC and let the operator rebuild it from the primary. Never do this on the primary.

Verified in the local lab: killing the primary pod promotes the replica and the API keeps answering (`scripts/test.sh`, step 7).
