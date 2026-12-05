# Roadmap

Items in **Done** are implemented for the next version; the others are
ideas, roughly ordered by value.

## Done in 1.0.0

### Reliability
- [x] **Retention**: prune old backups at the destination after a copy/move
      (`keep: { last: 3, daily: 7, weekly: 4, monthly: 6 }`), for every transport.
- [x] **Consistent MySQL dumps**: `--single-transaction --routines --triggers`
      by default in `mysql_dump`.
- [x] **Missing backup alert** ("dead man's switch"): `ping` notifier calling a
      healthchecks.io / Uptime Kuma style URL on success and failure.
- [x] **Notification conditions**: `notify via: ..., on: :failure` (`:always`,
      `:failure`, `:success`, `:change`).

### Commands
- [x] `tar_zstd`: tar + zstd compression (`.tar.zst`).
- [x] `postgresql_dump format: "custom"` (`pg_dump -Fc`, `.dump`).
- [x] `redis_dump`: consistent RDB snapshot.
- [x] `age_encrypt`: encryption with [age](https://age-encryption.org).

### Transports
- [x] `sftp`
- [x] `rsync` (over SSH)
- [x] `rclone` (70+ storage backends)
- [x] S3-compatible endpoints (`endpoint`, `path_style`): MinIO, Scaleway, OVH,
      Backblaze B2, Cloudflare R2.

### Notifiers
- [x] `webhook`: JSON POST (Slack, Mattermost, Teams, Discord, Google Chat…).

## Ideas

### Tests
- [ ] Replace the `bitnamilegacy/minio` image used by the acceptance tests
      (the official `minio/minio` image is no longer published on Docker Hub)
      by a maintained S3-compatible server.

### Databases and commands
- [ ] `pg_dumpall --globals-only` (roles and tablespaces).
- [ ] Dumps through `docker exec` (`container:` option).
- [ ] SQLite (`sqlite3 .backup`).

### Notifiers and monitoring
- [ ] ntfy / Gotify push notifications.
- [ ] Prometheus metrics (Pushgateway or textfile collector): duration, size,
      status, last success per job.

### Restore
- [ ] Automated restore verification of the last dump in a disposable
      container.
- [ ] `restore` command (download, decrypt, decompress).

### Packaging
- [ ] arm64 packages.
- [ ] Signed APT repository.
