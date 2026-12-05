# Getting started

This walkthrough backs up a PostgreSQL database on a remote server, encrypts
it, stores it on S3 and sends an e-mail.

## 1. Prepare SSH access

Create a key without passphrase and install it for a user on the target:

```
ssh-keygen -t ed25519 -N "" -f ~/.ssh/electric_sheep
ssh-copy-id -i ~/.ssh/electric_sheep.pub backup@web.example.com
```

The `backup` user must be able to run `pg_dump` (here through
`sudo -n -u postgres`). See [SSH](ssh.md).

## 2. Create an encryption key pair

```
gpg --quick-generate-key "Backups <backups@example.com>" rsa4096 encr never
gpg --export backups@example.com > backup_public.gpg
```

Keep the private key safe and offline. Only the public key is needed by the
master. See [encryption](secrets.md). To use age instead of GPG, see
[encrypting with age](secrets.md#encrypting-with-age).

## 3. Write the Sheepfile

```ruby
encrypt with: File.expand_path("backup_public.gpg")

ssh host_key_checking: "standard"

host "web",
     hostname: "web.example.com",
     private_key: File.expand_path("~/.ssh/electric_sheep")

job "web-db", description: "Production database" do
  resource "database", name: "app_production", host: "web"

  remotely as: "backup" do
    postgresql_dump sudo_as: "postgres"
    tar_gz delete_source: true
    encrypt delete_source: true
  end

  move to: "my-bucket/web", using: "s3",
       access_key_id: "AKIA...", secret_key: "..."

  notify via: "email",
         from: "sheep@example.com", to: "ops@example.com",
         using: :sendmail

  schedule :daily, at: "03:30"
end
```

Use absolute paths for keys, or paths relative to where you launch the command.

## 4. Trust the host

```
electric_sheep hostkeys -c ./Sheepfile
```

This fetches the host keys and stores them in `~/.ssh/known_hosts`. It is
required with `host_key_checking: "strict"` and optional with the default
`standard`.

## 5. Run the job once

```
electric_sheep work -c ./Sheepfile -j web-db -v
```

`-v` shows debug logs. Without `-j`, all jobs run in sequence.

## 6. Run it on schedule

```
electric_sheep start --daemon -c /etc/electric_sheep/Sheepfile \
  --logfile /var/log/electric_sheep.log --pidfile /var/run/electric_sheep.pid
```

Stop it with `electric_sheep stop --pidfile /var/run/electric_sheep.pid`.

## 7. Restore

Download the object from S3, decrypt it with the private key and extract it:

```
electric_sheep decrypt -k private.gpg app_production-...tar.gz.gpg app.tar.gz
tar xzf app.tar.gz
```

## Keep secrets out of the Sheepfile

Replace plain credentials with `encrypted("...")` values; see
[encryption and secrets](secrets.md).
