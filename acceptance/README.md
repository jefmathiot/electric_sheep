# Running acceptance tests

The Cucumber features in `../features` exercise Electric Sheep against a
disposable "remote host" running in Docker (sshd, MariaDB, PostgreSQL and
MongoDB). Nothing is installed on your machine besides the container.

## Prerequisites

* Ruby and the project's bundle (`bundle install`)
* Docker with the compose plugin
* Free local port 2222 (the container's sshd is published on `127.0.0.1:2222`)
* On the local machine (the "master"): `gpg`, `age`, `rsync` and `rclone`
  (`sudo apt install gnupg age rsync rclone`); `run.sh` checks them
* Free local port 8099 for the HTTP capture service (`HOOK_PORT` to change)
* Free local port 9000 for the MinIO S3-compatible service (`MINIO_PORT` to change)

## Run everything

From anywhere:

```
acceptance/run.sh
```

The script builds the image, starts the container, waits for it to be healthy,
runs `bundle exec cucumber` from the project root and always removes the
container afterwards.

* `KEEP=1 acceptance/run.sh` leaves the container running (stop it with
  `docker compose -f acceptance/docker-compose.yml -p electric-sheep-acceptance down -v`).
* Extra arguments are passed to Cucumber, so a single feature or scenario is:
  `acceptance/run.sh features/mysql_dump.feature` or
  `acceptance/run.sh features/scp_transport.feature:6`.
* Scenarios tagged `@wip` (known failures) are skipped; `WIP=1` includes them.

## Manual runs

```
KEEP=1 acceptance/run.sh features/defaults.feature   # starts the container
bundle exec cucumber features/tar_gz.feature         # iterate quickly
ssh -p 2222 -i acceptance/ssh/id_ed25519 -o StrictHostKeyChecking=no \
    -o UserKnownHostsFile=/dev/null sheep@127.0.0.1
```

Sheepfiles can also be run by hand from the project root:

```
bundle exec bin/electric_sheep work -c acceptance/Sheepfile -j mysql-dump
```

## The target container

`docker/target/Dockerfile` (Debian bookworm) provides:

* sshd on port 22, public key authentication only, user `sheep` (passwordless
  `sudo` restricted to `-u postgres`)
* MariaDB: database `control *db` (tables `table1`, `table2`), user
  `operator` / `pseudorandom`
* PostgreSQL: database `control*db`, role `operator` / `pseudorandom`
  (password login through `localhost`); `postgres` through `sudo -n -u postgres`
* Redis (`redis-server` on 127.0.0.1, seeded keys), `zstd`, `rsync`, `age`
* MongoDB (official repo), `mongodump` and `mongosh`: databases `control*db`
  and `controldb`

Fixtures are (re)created at every container start by `docker/target/fixtures.sh`.

## SSH keys

`ssh/id_ed25519` and `ssh/id_rsa` (4096 bits) are **test-only, passphrase-less
keys committed on purpose**; both are authorized for `sheep`. Never reuse them.
`run.sh` sets their mode to 600 (git does not preserve it); do the same if you
run Cucumber without `run.sh`.

## Other test-only material

* `age/key.txt` / `age/public_key.txt`: committed age key pair (never reuse).
* `docker/hook/server.py`: HTTP capture service (`GET /requests`) used by the
  notifier features.
