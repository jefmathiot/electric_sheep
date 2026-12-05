# Commands

Commands are used inside `remotely as: "user" do ... end` or `locally do ... end`.
Each takes the resource produced by the previous step and produces a new one.
Defaults can be set with `defaults_for command: "name", ...`.

| Command | Input | Output |
|---|---|---|
| `tar_gz` | file or directory | file with `.tar.gz` appended to the original extension (`dump.sql` → `dump.sql.tar.gz`) |
| `tar_zstd` | file or directory | file with `.tar.zst` appended to the original extension |
| `mysql_dump` | database | `.sql` file |
| `postgresql_dump` | database | `.sql` file, or `.dump` with `format: "custom"` |
| `mongodb_dump` | database | directory (use `tar_gz` next) |
| `redis_dump` | database (the Redis instance) | `.rdb` file |
| `encrypt` | file | file with `.gpg` appended (`dump.sql.tar.gz` → `dump.sql.tar.gz.gpg`) |
| `age_encrypt` | file | file with `.age` appended (`dump.sql.tar.zst` → `dump.sql.tar.zst.age`) |

## tar_gz

| Option | Description |
|---|---|
| `exclude` | Path/pattern or array of them, passed to `tar --exclude`. Directories only. |
| `delete_source` | When true, removes the input after compression. |

```ruby
tar_gz exclude: ["*.log", "tmp"], delete_source: true
```

## tar_zstd

Same as `tar_gz`, but compresses with [zstd](https://facebook.github.io/zstd/)
(multi-threaded), which is usually faster and smaller. Produces `.tar.zst`.

| Option | Default | Description |
|---|---|---|
| `level` | `3` | zstd compression level, 1 to 19 (otherwise the command fails). |
| `exclude` | | Path/pattern or array of them, passed to `tar --exclude`. Directories only. |
| `delete_source` | `false` | When true, removes the input after compression. |

The tarball is first written to a temporary file next to the archive, then
compressed, so that a `tar` failure is never hidden by the pipeline. You
therefore need temporary disk space equal to the uncompressed archive on the
host running the command.

```ruby
tar_zstd level: 6, exclude: ["*.log", "tmp"], delete_source: true
```

Extract with `tar --zstd -xf archive.tar.zst` (or `zstd -d`).

## mysql_dump

| Option | Description |
|---|---|
| `user` | MySQL user. Without it, no credentials are passed. |
| `password` | Password (masked in logs, accepts `encrypted(...)`). |
| `exclude_tables` | Table name or array, passed as `--ignore-table`. |
| `single_transaction` | Default `true`. Set to `false` to drop `--single-transaction`. |
| `routines` | Default `true`. Set to `false` to drop `--routines`. |
| `triggers` | Default `true`. Set to `false` to drop `--triggers`. |

Uses `mysqldump` with `--single-transaction --routines --triggers`: InnoDB
tables are dumped in a consistent snapshot without locking them, and stored
procedures, functions and triggers are included. Set
`single_transaction: false` for non-transactional engines such as MyISAM
(tables are then locked by `mysqldump`'s default behavior).

Dumping routines requires the `SHOW_ROUTINE` privilege (MySQL 8.0.20+,
MariaDB 10.2.3+) or `SELECT` on `mysql.proc` (older versions); dumping
triggers requires `TRIGGER`. If the user lacks them, `mysqldump` fails with
"insufficient privileges to SHOW CREATE PROCEDURE": grant the privileges or
set `routines: false` / `triggers: false`.

## postgresql_dump

| Option | Description |
|---|---|
| `user` | Role (`-U`). |
| `password` | Password (`PGPASSWORD`, masked in logs). |
| `sudo_as` | Run `pg_dump` with `sudo -n -u <user>` (passwordless sudo needed). |
| `login_host` | Server host (`-h`). |
| `exclude_tables` | Table name or array; data and definition are excluded. |
| `format` | `"plain"` (default) or `"custom"`. Any other value fails the command. |

With `format: "plain"` the output is a `.sql` file. With `format: "custom"`
the command runs `pg_dump -Fc` and produces a compressed `.dump` file, which
is restored with `pg_restore` (and allows selective and parallel restores).
Compressing it again is not worthwhile.

Prompting is disabled (`--no-password`), so authentication must work
non-interactively.

## mongodb_dump

| Option | Description |
|---|---|
| `user` | User; credentials are only sent if set. |
| `password` | Password (masked, accepts `encrypted(...)`). |

Uses `mongodump`, producing a directory.

```ruby
remotely as: "backup" do
  mongodb_dump user: "ops", password: encrypted("...")
  tar_gz delete_source: true
end
```

## redis_dump

Takes a full snapshot of a Redis instance with `redis-cli --rdb` and produces
a `.rdb` file. The `database` resource name is only informative, the whole
instance is dumped.

| Option | Description |
|---|---|
| `redis_host` | Server host (`-h`). Defaults to the `redis-cli` default (localhost). |
| `port` | Server port (`-p`). |
| `user` | ACL user (`--user`). |
| `password` | Password (masked, accepts `encrypted(...)`). It is passed through the `REDISCLI_AUTH` environment variable, so it appears neither in the process list nor in the logs. |

```ruby
job "cache" do
  resource "database", name: "redis", host: "cache"
  remotely as: "backup" do
    redis_dump redis_host: "127.0.0.1", port: 6379, password: encrypted("...")
    tar_zstd delete_source: true
  end
  move to: "my-bucket/redis", using: "s3"
end
```

## encrypt

Encrypts a file with the GPG public key declared by the top-level
`encrypt with:`. The key is copied to a temporary keyring on the shell host, so
no key needs to be installed there, and `gpg` must exist on that host.

| Option | Description |
|---|---|
| `public_key` | Override the public key file (read on the master). Defaults to the global `encrypt with:` value. |
| `delete_source` | Remove the unencrypted input. |

See [encryption](secrets.md) for decryption. For age, see [`age_encrypt`](#age_encrypt).

## age_encrypt

Encrypts a file with [age](https://age-encryption.org), using public keys
(recipients) only: no secret is needed on the host. The `age` binary must be
installed on the host where the command runs (`apt install age`), otherwise the
job fails with a `Missing tool "age"` error. The output is the input name with
`.age` appended (`dump.sql.tar.zst` becomes `dump.sql.tar.zst.age`).

| Option | Required | Default | Description |
|---|---|---|---|
| `recipients` | one of `recipients` / `recipients_file` | | An age public key (`age1...`) or SSH public key (`ssh-ed25519 ...`, `ssh-rsa ...`), or an array of them (`age -r`). |
| `recipients_file` | one of `recipients` / `recipients_file` | | Path to a file listing recipients, on the host running the command (`age -R`). Can be combined with `recipients`. |
| `armor` | no | `false` | Produce ASCII-armored text output (`age -a`). |
| `delete_source` | no | `false` | Remove the unencrypted input. |

With neither `recipients` nor `recipients_file`, the command fails with
`age_encrypt requires at least one of the "recipients" or "recipients_file"
options`.

```ruby
age_encrypt recipients: ["age1ql3z7hjy54pw3hyww5ayyfg7zqgvc7w3j2elw8zmrj2kg5sfn9aqmcac8p",
                         "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAA... ops"],
            delete_source: true
```

Decrypt with the `age` binary, not with `electric_sheep decrypt` (GPG only):
`age -d -i key.txt -o dump.sql.tar.zst dump.sql.tar.zst.age`. Key generation,
SSH keys, multiple recipients and restore steps are covered in
[encryption](secrets.md#encrypting-with-age).

## Chaining example

```ruby
job "docs" do
  resource "directory", path: "/srv/docs", host: "files"
  remotely as: "backup" do
    tar_gz exclude: "*.tmp"
    encrypt delete_source: true
  end
  move to: "localhost", using: "scp", as: "backup"
end
```
