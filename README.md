# Electric Sheep IO

Agentless backups driven from a single utility machine.

Electric Sheep runs backup jobs described in a Ruby DSL file (the `Sheepfile`).
It connects to your servers over SSH, dumps databases, compresses and encrypts
files, then copies or moves the archives to another host (SCP) or to Amazon S3.
Nothing has to be installed or configured on the target hosts, and e-mail
notifications tell you whether each job succeeded.

## Features

- Agentless: only SSH access is needed on the target hosts.
- Resources: files, directories, databases and S3 objects.
- Commands: `tar_gz`, `mysql_dump`, `postgresql_dump`, `mongodb_dump`, `encrypt`.
- Transports: SCP between hosts, Amazon S3.
- Notifications by e-mail (any delivery method supported by the Mail gem).
- GPG encryption of backups and of secrets stored in the Sheepfile.
- Built-in scheduler (hourly, daily, weekly, monthly, cron) with a daemon mode.
- Ed25519, ECDSA and RSA SSH keys, strict or standard host key checking.
- Debian/Ubuntu packages with an embedded Ruby.

## Quick example

```ruby
# Sheepfile
encrypt with: "/etc/electric_sheep/backup_public.gpg"

host "web", hostname: "web.example.com", private_key: "~/.ssh/id_ed25519"

job "web-db", description: "Production database" do
  resource "database", name: "app_production", host: "web"
  remotely as: "backup" do
    postgresql_dump sudo_as: "postgres"
    tar_gz delete_source: true
    encrypt delete_source: true
  end
  move to: "my-bucket/web", using: "s3",
       access_key_id: "AKIA...", secret_key: "..."
  notify via: "email", from: "sheep@example.com", to: "ops@example.com",
         using: :sendmail
  schedule :daily, at: "03:30"
end
```

```
electric_sheep work          # run all jobs once
electric_sheep start -d      # run the scheduler in the background
```

## Installation

- Debian/Ubuntu: build the package with `packaging/build.sh <distribution>`
  and install the resulting `.deb` with `sudo apt install ./electric-sheep_*.deb`.
- From source (Ruby >= 4.0): `bundle install && bundle exec rake build`, then
  `gem install pkg/electric_sheep-*.gem`.

See [docs/installation.md](docs/installation.md).

## Documentation

- [Overview and concepts](docs/index.md)
- [Installation](docs/installation.md)
- [Getting started](docs/getting-started.md)
- [Command line](docs/cli.md)
- [Sheepfile reference](docs/sheepfile.md)
- [Commands](docs/commands.md)
- [Transports](docs/transports.md)
- [Notifications](docs/notifications.md)
- [Scheduling](docs/scheduling.md)
- [Secrets and encryption](docs/secrets.md)
- [SSH](docs/ssh.md)
- [Development](docs/development.md)

## Development

```
bundle install
bundle exec rake test     # unit tests
bundle exec rubocop       # style
acceptance/run.sh         # acceptance tests, requires Docker
```

See [docs/development.md](docs/development.md). Contributions are welcome: fork,
create a feature branch, and open a pull request.

## License

MIT, see [LICENSE.txt](LICENSE.txt).
