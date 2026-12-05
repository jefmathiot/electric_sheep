# Installation

## Debian and Ubuntu packages

Packages embed their own Ruby: no system Ruby is required. They install to
`/opt/electric_sheep` and provide the command `/usr/bin/electric_sheep`.

Supported distributions: `debian-12` (bookworm), `debian-13` (trixie),
`ubuntu-22.04`, `ubuntu-24.04`.

Build (only Docker is required):

```
packaging/build.sh debian-12      # or debian-13, ubuntu-22.04, ubuntu-24.04
packaging/build.sh all            # every distribution
```

The package is written to
`packaging/dist/electric-sheep_<version>-1~<codename>_amd64.deb`. Install it:

```
sudo apt install ./packaging/dist/electric-sheep_<version>-1~bookworm_amd64.deb
```

Test a package with `packaging/test.sh <distribution>` (or `all`). It
installs the package with `apt` in a pristine container of the distribution
(which proves its dependencies resolve), checks the embedded Ruby and its
native extensions, validates every SSH key type, runs a local backup job
(tar_gz + GPG), runs a remote job over SSH against the acceptance target
container (mysql_dump + tar_gz + SCP), then purges the package. Use
`NO_TARGET=1` to skip the remote job.

### What the package contains

| Path | Content |
|---|---|
| `/opt/electric_sheep/embedded` | Ruby 4.0 (compiled from source, independent of the system Ruby) |
| `/opt/electric_sheep/app` | Electric Sheep IO |
| `/opt/electric_sheep/vendor/bundle` | Locked gem dependencies (`Gemfile.lock`) |
| `/usr/bin/electric_sheep` | Command wrapper |
| `/lib/systemd/system/electric-sheep.service` | Service running the scheduler (not enabled) |

Package dependencies on system libraries (`libssl3`, `libyaml`, …) are
computed at build time with `dpkg-shlibdeps`.

### Running the scheduler as a service

The package creates an `electric-sheep` system user (home
`/var/lib/electric_sheep`) and ships a systemd unit that runs
`electric_sheep start` with `/etc/electric_sheep/Sheepfile`, logging to
`/var/log/electric_sheep/electric_sheep.log`. It is not enabled by default:

```
sudo editor /etc/electric_sheep/Sheepfile
# The SSH key used by the jobs, readable by the service user only
sudo install -o electric-sheep -g electric-sheep -m 600 id_ed25519 /var/lib/electric_sheep/id_ed25519
sudo systemctl enable --now electric-sheep
```

Only jobs with a `schedule` are run by the scheduler. Purging the package
keeps `/etc/electric_sheep`, `/var/lib/electric_sheep` and the system user.

## From source (gem)

Requires Ruby >= 4.0.

```
git clone https://github.com/servebox/electric_sheep.git
cd electric_sheep
bundle install
bundle exec rake build
gem install pkg/electric_sheep-*.gem
```

Or run directly from the checkout with `bundle exec bin/electric_sheep`.

## Runtime requirements

Electric Sheep IO shells out to standard tools. Apart from `zstd`, which the
Debian package depends on (used locally by `tar_zstd`), none of them is a
package dependency: install only what the commands and transports of your
Sheepfiles need.

Required tools are checked at run time, on the host where they are used and
before the command or transport does anything. A missing tool fails the job
like any other error, with an actionable message:

```
Missing tool "age" on host "db-server" (Debian/Ubuntu package: age)
```

All the missing tools are reported at once. If the check itself cannot run
(for example because of a connection issue), the original error is reported
instead.

On the master:

- `gpg`, if you use `encrypt`/`decrypt` or encrypted secrets.
- `ssh-keygen` and `ssh-keyscan` (package `openssh-client`), for
  `electric_sheep hostkeys`.
- `rsync` and `ssh`, if you use the `rsync` transport.
- `rclone` (and an `rclone.conf` declaring your remotes), if you use the
  `rclone` transport.

On target hosts, only the tools needed by the commands you use:

| Command | Needs |
|---|---|
| `tar_gz` | `tar` |
| `mysql_dump` | `mysqldump`, `mysql` |
| `postgresql_dump` | `pg_dump`, `psql` (and `sudo` for `sudo_as`) |
| `mongodb_dump` | `mongodump`, `mongosh` (MongoDB Database Tools and Shell) |
| `tar_zstd` | `tar`, `zstd` |
| `redis_dump` | `redis-cli` (package `redis-tools`) |
| `encrypt` | `gpg` (on the host, and on the master) |
| `age_encrypt` | `age` |
| `rsync` transport | `rsync` on the remote host as well |

Verify the installation:

```
electric_sheep version
```
