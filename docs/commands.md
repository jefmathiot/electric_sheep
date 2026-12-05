# Commands

Commands are used inside `remotely as: "user" do ... end` or `locally do ... end`.
Each takes the resource produced by the previous step and produces a new one.
Defaults can be set with `defaults_for command: "name", ...`.

| Command | Input | Output |
|---|---|---|
| `tar_gz` | file or directory | file with `.tar.gz` appended to the original extension (`dump.sql` → `dump.sql.tar.gz`) |
| `mysql_dump` | database | `.sql` file |
| `postgresql_dump` | database | `.sql` file |
| `mongodb_dump` | database | directory (use `tar_gz` next) |
| `encrypt` | file | file with `.gpg` appended (`dump.sql.tar.gz` → `dump.sql.tar.gz.gpg`) |

## tar_gz

| Option | Description |
|---|---|
| `exclude` | Path/pattern or array of them, passed to `tar --exclude`. Directories only. |
| `delete_source` | When true, removes the input after compression. |

```ruby
tar_gz exclude: ["*.log", "tmp"], delete_source: true
```

## mysql_dump

| Option | Description |
|---|---|
| `user` | MySQL user. Without it, no credentials are passed. |
| `password` | Password (masked in logs, accepts `encrypted(...)`). |
| `exclude_tables` | Table name or array, passed as `--ignore-table`. |

Uses `mysqldump`.

## postgresql_dump

| Option | Description |
|---|---|
| `user` | Role (`-U`). |
| `password` | Password (`PGPASSWORD`, masked in logs). |
| `sudo_as` | Run `pg_dump` with `sudo -n -u <user>` (passwordless sudo needed). |
| `login_host` | Server host (`-h`). |
| `exclude_tables` | Table name or array; data and definition are excluded. |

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

## encrypt

Encrypts a file with the GPG public key declared by the top-level
`encrypt with:`. The key is copied to a temporary keyring on the shell host, so
no key needs to be installed there, and `gpg` must exist on that host.

| Option | Description |
|---|---|
| `public_key` | Override the public key file (read on the master). Defaults to the global `encrypt with:` value. |
| `delete_source` | Remove the unencrypted input. |

See [secrets](secrets.md) for decryption.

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
