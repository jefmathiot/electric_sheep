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
