# PostgresWALArchiveFailing and PostgresNoRecentBackup

WAL files are not reaching the object store, or no base backup has succeeded in 36 hours. Until fixed, point-in-time recovery has a gap and the primary's disk fills with unarchived WAL.

1. Latest backups and their state.
   ```bash
   kubectl -n orders get backup
   kubectl -n orders describe backup <name>
   ```
2. Archiver errors from the primary.
   ```bash
   kubectl -n orders logs <primary-pod> -c postgres | grep -i -E "archive|barman" | tail -20
   ```
3. Check the target.
   - Local lab: `kubectl -n object-store get pods` and the `create-bucket` job.
   - AWS: the IAM role annotation on the service account (`kubectl -n orders get sa orders-db -o yaml`), the bucket policy, and the KMS key. A common break is a role that no longer trusts the service account.
4. Once the target is reachable, take a backup now to confirm: apply a `Backup` for `orders-db` (see `scripts/restore-test.sh`) and wait for `phase: completed`.
5. Watch the primary's disk while WAL is backed up: `kubectl -n orders exec <primary-pod> -c postgres -- df -h /var/lib/postgresql/data`.
