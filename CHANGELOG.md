# Changelog

This project follows [semantic versioning](https://semver.org) since 1.0.0.

## 1.0.0 - 2026-12-05

The features below were first published for testing as 0.8.0.rc1.

### Added

* Commands: `tar_zstd` (`level`, `exclude`, `delete_source`), `redis_dump`
  (`redis_host`, `port`, `user`, `password`), `age_encrypt` (`recipients`,
  `recipients_file`, `armor`, `delete_source`), and `format: "custom"` for
  `postgresql_dump` (`pg_dump -Fc`, `.dump` files).
* Transports: `sftp`, `rsync` (`compress`, `options`) and `rclone` (`config`,
  `flags`), with the `rclone_object` resource.
* Notifiers: `webhook` (generic, Slack, Discord and Teams formats, `headers`,
  `timeout`) and `ping` (dead man's switch for healthchecks.io, Uptime Kuma,
  `failure_url`).
* Notification conditions: `on:` (`:always`, `:failure`, `:success`,
  `:change`) on every notifier.
* Retention: `keep:` option on `copy` and `move` to prune old backups at the
  destination (see `docs/retention.md`).
* S3-compatible services (MinIO, Scaleway, OVH, Backblaze B2, Cloudflare R2,
  Wasabi, Garage...): `endpoint` and `path_style` (default `true` with an
  endpoint) options on the `s3` transport, `endpoint` on `s3_object`.
* Commands and transports check the external tools they need (`age`,
  `redis-cli`, `rsync`, `rclone`…) on the host where they run, and fail
  with a message listing the missing tools and their Debian/Ubuntu packages.

### Changed

* `mysql_dump` now runs `mysqldump --single-transaction --routines --triggers`
  by default, for consistent dumps including stored procedures and triggers.
  Set `single_transaction: false` to restore the previous locking behavior,
  and `routines: false` / `triggers: false` for users lacking the privileges
  to read routines or triggers.
* The Debian/Ubuntu packages depend on `zstd`; other tools are checked at run
  time instead of being declared as dependencies.

### Fixed

* Option handling: explicit `false` values were ignored (the default
  applied instead), and options named like `Kernel` methods (such as `format`)
  were broken.

## 0.7.0.rc1 - 2026-12-05

### Added

* Debian/Ubuntu packages (Debian 12 and 13, Ubuntu 22.04 and 24.04) built with
  Docker (`packaging/build.sh`), embedding their own Ruby, with dependencies
  computed by `dpkg-shlibdeps`, a systemd unit and an install test harness
  (`packaging/test.sh`).
* Docker-based acceptance test harness (`acceptance/run.sh`) replacing Vagrant.
* Support for Ed25519 and ECDSA SSH keys, and for keys in the OpenSSH format.
  Default keys tried: `~/.ssh/id_ed25519`, `~/.ssh/id_ecdsa`, `~/.ssh/id_rsa`.
* Documentation in `docs/`.
* GitHub Actions CI.
* Added an 'ssh' DSL verb to specify SSH options (path to a `known_hosts` file, and host keys checking behavior).
* Add an 'hostkeys' CLI command used to refresh key cache.
* Add an 'exclude' options to the 'tar_gz ' command  - enhancement [#6](https://github.com/servebox/electric_sheep/issues/6).
* Add the `exclude_tables` option to the 'mysql_dump' command - enhancement
[#22](https://github.com/servebox/electric_sheep/issues/22).
* Add the `exclude_tables` option to the 'pg_dump' command - enhancement
[#22](https://github.com/servebox/electric_sheep/issues/22).
* Add `private_key_data` option on hosts and jobs

### Changed

* Requires Ruby 4.0 (also embedded in the packages); all dependencies upgraded (ActiveSupport 8, Thor 1,
  net-ssh 8, net-scp 4, Mail 2.9, Premailer 1.x).
* `fog` replaced by `fog-aws`, `parse-cron` by `fugit`, `posix-spawn` by
  `Open3`; unused `session` and `git_rev` dependencies removed.
* `mongodb_dump` uses `mongosh` instead of the legacy `mongo` shell (removed
  in MongoDB 6).
* `tar_gz` and `encrypt` append their extension instead of replacing the
  original one: `dump.sql` becomes `dump.sql.tar.gz` then
  `dump.sql.tar.gz.gpg` (previously `dump.tar.gz` and `dump.gpg`).
* Email notifications embed their images as inline attachments instead of
  loading them from `assets.electricsheep.io`.
* SSH host key checking uses net-ssh's `accept_new` (standard) and `always`
  (strict) verifiers.

### Fixed

* Compatibility with recent OpenSSH servers (`rsa-sha2-*` signatures,
  modern key exchange algorithms).
* GPG key detection with GnuPG 2.4 (secret keys were not listed).
* Encryption options (`with:`) were shadowed by ActiveSupport's `Object#with`.
* `hostkeys` confirmation prompt never accepted the answer.
* `hostkeys` passed wrong arguments to `ssh-keygen -R`.
* `mongodb_dump` used a bash-only redirection which backgrounded the command
  under `sh`.
* Clear error for invalid weekly schedule days and cron expressions.
* Fixed [#16](https://github.com/servebox/electric_sheep/issues/16) (avoid sensitive data, such as passwords, to be shown verbose mode is active).
* Fixed [#15](https://github.com/servebox/electric_sheep/issues/15) (exception is raised if there is a whitespace inside the jobname).

## 0.5.0 - 2015-06-24

### Added

* Added an `encrypt` command to encrypt backup files using GPG.
* Added a `decrypt` CLI command to decrypt backup files using GPG.
* Added a `load` DSL verb to load external Sheepfiles - enhancement [#7](https://github.com/servebox/electric_sheep/issues/7).
* Allow multiple schedules of the same job - enhancement [#10](https://github.com/servebox/electric_sheep/issues/10).
* Added support for Cron expressions in scheduling - enhancement [#11](https://github.com/servebox/electric_sheep/issues/11).

## 0.4.0 - 2015-02-25

### Added

* Added a `--daemon` option to start the master in the background.
* Added a Docker image.

### Changed

* Changed the default startup mode which does not place the master process in
  the background anymore.
* In default startup mode, the master does not write its pid to a file anymore.

## 0.3.0 - 2015-02-10

### Added

* Added GPG support for encryption and decryption of secrets.
* Added the `decrypt` verb to the DSL.

### Deprecated

* Deprecated the `project` DSL noun in favor of the `job` one.
* Deprecated the `private_key` DSL method in favor of the `private_key` option.
* Deprecated encryption of secrets and credentials using OpenSSL (OpenSSL keys
  are still in use for SSH/SCP, though).

### Removed

* Removed all authentication methods except `publickey` for SSH and SCP.

### Fixed

* Fixed #5 (`encrypted` does not work outside jobs).
