# Transports

A transport is a `copy` or `move` step. `copy` keeps the source; `move` removes
it once the transfer is done. The transported file keeps its timestamped name.

```ruby
copy to: "backup-host", using: "scp", as: "backup"
move to: "my-bucket/path", using: "s3", access_key_id: "...", secret_key: "..."
```

## scp

Copies between hosts over SSH. Either the source or the destination may be
`localhost`. Both SSH endpoints use the job and host key settings described in
[SSH](ssh.md).

| Option | Required | Description |
|---|---|---|
| `to` | yes | Id of a declared host, or `"localhost"`. |
| `as` | no | SSH user used for the connection. |

Files land in the destination host's working directory
(`$HOME/.electric_sheep` by default).

```ruby
host "store", hostname: "store.example.com", working_directory: "/data/backups"

job "files" do
  resource "directory", path: "/srv/files", host: "web"
  remotely as: "backup" do
    tar_gz delete_source: true
  end
  move to: "store", using: "scp", as: "backup"
end
```

## sftp

Same behavior and options as `scp`, using the SFTP protocol (for servers where
SCP is disabled). Either the source or the destination is `localhost`.

| Option | Required | Description |
|---|---|---|
| `to` | yes | Id of a declared host, or `"localhost"`. |
| `as` | no | SSH user used for the connection. |

```ruby
move to: "store", using: "sftp", as: "backup"
```

## rsync

Transfers with the `rsync` binary of the master, over SSH, using the same
key and host key settings as `scp` (see [SSH](ssh.md)). Uploads (master to
host) and downloads (host to master) are supported; `rsync` and `ssh` must be
installed on the master, and `rsync` on the remote host. Directories are
synchronized with their content; partial transfers are kept (`--partial`).

| Option | Required | Description |
|---|---|---|
| `to` | yes | Id of a declared host, or `"localhost"`. |
| `as` | no | SSH user used for the connection. |
| `compress` | no | When true, adds `-z`. |
| `options` | no | Array of extra rsync flags, each one shell-escaped (e.g. `["--bwlimit=5000"]`). |

```ruby
copy to: "store", using: "rsync", as: "backup",
     compress: true, options: ["--bwlimit=5000"]
```

## rclone

Transfers with the `rclone` binary of the master, which gives access to more
than 70 storage backends (Google Drive, Azure, B2, Dropbox, SFTP, WebDAV...).
The remotes are defined in an rclone configuration file (`rclone config`);
`rclone` must be installed on the master. Everything runs on the master:
uploads from `localhost` and downloads to `localhost` are supported.

| Option | Required | Description |
|---|---|---|
| `to` | yes | `"remote:path"`, where `remote` is declared in the rclone configuration. Use `"localhost"` to download. |
| `config` | no | Path to the `rclone.conf` file (`--config`). Defaults to rclone's own lookup. |
| `flags` | no | Array of extra rclone flags, each one shell-escaped (e.g. `["--transfers=2"]`). |

```ruby
move to: "gdrive:backups/web", using: "rclone",
     config: "/etc/electric_sheep/rclone.conf", flags: ["--bwlimit=2M"]
```

To download, start the job with an `rclone_object` resource (`remote`, `path`,
and `kind: "directory"` for a directory) and send it to `localhost`:

```ruby
job "restore" do
  resource "rclone_object", remote: "gdrive", path: "backups/web/app-20240131-033000.sql.tar.zst.age"
  copy to: "localhost", using: "rclone"
end
```

## Retention

`copy` and `move` can prune old backups at the destination with `keep:`. See
[retention](retention.md).

## s3

Uses `fog-aws`.

| Option | Required | Default | Description |
|---|---|---|---|
| `to` | yes | | `"bucket"` or `"bucket/prefix/path"`, or `"localhost"` to download. |
| `access_key_id` | yes | | AWS access key. |
| `secret_key` | yes | | AWS secret (masked, accepts `encrypted(...)`). |
| `region` | no | `us-east-1` | AWS region. |

Large files (over 10 MB) are uploaded in multipart chunks. Set the credentials
once with `defaults_for transport: "s3", ...`.

### Download from S3

Start the job with an `s3_object` resource and send it to `localhost`:

```ruby
job "restore" do
  resource "s3_object", bucket: "my-bucket", path: "web/app-20240131-033000.sql.tar.gz.gpg"
  copy to: "localhost", using: "s3"
end
```

The bucket must already exist.
