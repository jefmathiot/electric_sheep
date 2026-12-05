# Electric Sheep IO

Electric Sheep is a backup orchestrator. A single **master** machine reads a
`Sheepfile`, connects to remote hosts over SSH, runs commands there (dump,
compress, encrypt), then moves the resulting archives with SCP, SFTP, rsync,
rclone or to Amazon S3.
No agent is installed on the targets.

## Concepts

**Master.** The machine where Electric Sheep runs. It can run jobs once
(`electric_sheep work`) or stay alive and run them on their schedules
(`electric_sheep start`). The master is also known in the Sheepfile as the host
`localhost`.

**Host.** A remote machine reachable over SSH, declared with `host`. Hosts have
a hostname, SSH port, optional private key and a working directory.

**Job.** A named pipeline: it starts with a resource, then goes through a
sequence of steps (shells and transports), and may notify and be scheduled.

**Resource.** The thing a job works on, and what each step produces:
`file`, `directory`, `database`, `s3_object` or `rclone_object`. A step receives the resource
produced by the previous one (e.g. a database becomes a `.sql` file, then a
`.tar.gz` archive).

**Shell and commands.** A `remotely` (over SSH, as a given user) or `locally`
block is a shell. Inside it you list commands (`mysql_dump`, `tar_gz`,
`encrypt`, `age_encrypt`...), executed in order. See [commands](commands.md).

**Transport.** A `copy` or `move` step that sends the current resource to
another host (`scp`, `sftp`, `rsync`), an rclone remote or an S3 bucket (`s3`).
`move` removes the source once transferred, and `keep:` prunes old backups at
the destination. See [transports](transports.md) and [retention](retention.md).

**Notifier.** Sends a report when a job finishes, successfully or not
(`email`, `webhook`, `ping`), optionally only on failure or on status change.
See [notifications](notifications.md).

**Working directory.** Each host stores intermediate files in a working
directory, `$HOME/.electric_sheep` by default. Relative paths are resolved
against it. Set it per host with `working_directory:`, or for the master with the
top-level `working_directory` verb.

**Timestamped artifacts.** Files produced by commands are named
`<basename>-<YYYYmmdd-HHMMSS><extension>` (UTC), for example
`app_production-20240131-033000.sql`, then `...sql.tar.gz`, then `...tar.gz.gpg`.
The timestamp is set by the first produced artifact and kept through the whole
pipeline, so successive runs never overwrite each other.

## How a run works

```
resource (database "app")                      on host "web"
  -> postgresql_dump        app-20240131-033000.sql
  -> tar_gz                 app-20240131-033000.sql.tar.gz
  -> encrypt                app-20240131-033000.sql.tar.gz.gpg
  -> move to S3             s3://my-bucket/web/app-20240131-033000.sql.tar.gz.gpg
  -> notify by e-mail
```

If a step fails, the job stops, the failure is logged and notifiers still run
(the subject then starts with `BACKUP FAILED`).

## Where to go next

[Installation](installation.md), [Retention](retention.md), [Getting started](getting-started.md),
[CLI](cli.md), [Sheepfile reference](sheepfile.md), [Encryption (GPG and age)](secrets.md).
