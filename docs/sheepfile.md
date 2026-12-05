# Sheepfile reference

The Sheepfile is plain Ruby evaluated by Electric Sheep, so you can use
variables, conditionals and `ENV`. Unknown verbs raise
`Unknown command '<name>' in Sheepfile`.

## Top-level verbs

| Verb | Description |
|---|---|
| `host id, options` | Declare a remote host. |
| `job id, options do ... end` | Declare a job. |
| `working_directory dir` | Working directory of the master (localhost). |
| `defaults_for agent_type: "name", option: value` | Default options for a command, transport or notifier. |
| `ssh options` | SSH host key checking settings. |
| `encrypt with: public_key_file` | Public key used by the `encrypt` command. |
| `decrypt with: private_key_file` | Private key used to decrypt `encrypted(...)` values. |
| `load path` | Load another Sheepfile, or every file of a directory. Relative to the main Sheepfile directory. |
| `encrypted("cipher")` | Value decrypted at run time. See [secrets](secrets.md). |

## host

```ruby
host "web", hostname: "web.example.com", ssh_port: 2222,
     working_directory: "/var/backups/sheep", private_key: "~/.ssh/web"
```

| Option | Required | Default | Description |
|---|---|---|---|
| `hostname` | yes | | DNS name or IP. |
| `ssh_port` | no | 22 | SSH port. |
| `description` | no | | Free text. |
| `working_directory` | no | `$HOME/.electric_sheep` | Remote working directory. |
| `private_key` | no | | Path to a private key file. |
| `private_key_data` | no | | Private key content (accepts `encrypted(...)`). |

`localhost` always exists and designates the master.

## job

```ruby
job "id", description: "Human name", private_key: "/path" do
  resource ...
  remotely as: "user" do ... end
  locally do ... end
  copy to: ..., using: ...
  move to: ..., using: ...
  notify via: ...
  schedule :daily, at: "02:00"
end
```

| Option | Description |
|---|---|
| `description` | Shown in logs and notifications as `description (id)`. |
| `private_key`, `private_key_data` | Key for all the job's SSH connections, unless the host defines one. |

Job ids may contain spaces. Steps run in the order they are written.

### resource

`resource type, options`: the starting point of the job. Without `host:`
the resource lives on `localhost`.

| Type | Options |
|---|---|
| `file` | `path` (or `parent` + `basename` + `extension`), `host` |
| `directory` | `path`, `host` |
| `database` | `name`, `host` |
| `s3_object` | `bucket`, `path`, `region`, `endpoint` |
| `rclone_object` | `remote`, `path`, `kind` (`file` or `directory`) |

Relative paths are resolved from the host working directory. Database names
are passed to the shell safely escaped.

### remotely / locally

`remotely as: "user" do ... end` opens an SSH session to the host of the current
resource, as `user`. `locally do ... end` runs on the master. Inside, list
[commands](commands.md) in order; each receives the previous output.

### copy / move

`copy to:, using:, as:` and `move to:, using:, as:`. `move` deletes the source
after transfer. Transports: `scp`, `sftp`, `rsync`, `rclone`, `s3`, with their
options described in [transports](transports.md). Options set in
`defaults_for` apply. Add `keep:` to prune old backups at the destination, see
[retention](retention.md).

### notify

`notify via: "email" | "webhook" | "ping", ...` See
[notifications](notifications.md). Several `notify` lines are allowed. All
notifiers accept `on:` (`:always`, `:failure`, `:success`, `:change`).

### schedule

`schedule :hourly | :daily | :weekly | :monthly | :cron, options`. Several
schedules per job are allowed. See [scheduling](scheduling.md).

## ssh

```ruby
ssh host_key_checking: "strict", known_hosts: "/etc/electric_sheep/known_hosts"
```

| Option | Default | Description |
|---|---|---|
| `host_key_checking` | `standard` | `standard` or `strict`. See [SSH](ssh.md). |
| `known_hosts` | `~/.ssh/known_hosts` | Known hosts file. |

## defaults_for

Gives default options to an agent; options given in the job win.

```ruby
defaults_for transport: "s3", access_key_id: "AKIA...",
             secret_key: encrypted("..."), region: "eu-west-1"
defaults_for notifier: "email", from: "sheep@example.com",
             to: "ops@example.com", using: :smtp, with: { address: "smtp" }
defaults_for command: "tar_gz", delete_source: true
```

The key is `command`, `transport` or `notifier`; the agent must exist.

## load

```ruby
load "jobs/web"      # a file
load "jobs"          # every file in the directory
```

## Complete example

```ruby
working_directory "/var/lib/electric_sheep"
ssh host_key_checking: "strict"
decrypt with: "/etc/electric_sheep/private.gpg"
encrypt with: "/etc/electric_sheep/public.gpg"

defaults_for transport: "s3", access_key_id: "AKIA...",
             secret_key: encrypted("hQEM...")

host "db", hostname: "db.example.com", private_key: "~/.ssh/id_ed25519"

job "mysql" do
  resource "database", name: "shop", host: "db"
  remotely as: "backup" do
    mysql_dump user: "backup", password: encrypted("hQEM..."),
               exclude_tables: %w(sessions cache)
    tar_gz delete_source: true
    encrypt delete_source: true
  end
  move to: "my-bucket/mysql", using: "s3"
  schedule :daily, at: "04:00"
end
```
