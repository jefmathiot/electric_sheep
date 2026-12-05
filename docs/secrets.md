# Secrets and encryption

Electric Sheep uses GPG (`gpg` on the master) for two purposes: encrypting
backups, and keeping secrets out of the Sheepfile.

## Encrypting backups

Declare a public key at the top of the Sheepfile, then use `encrypt`:

```ruby
encrypt with: "/etc/electric_sheep/backup_public.gpg"

job "db" do
  resource "database", name: "app", host: "db"
  remotely as: "backup" do
    mysql_dump
    tar_gz delete_source: true
    encrypt delete_source: true
  end
  move to: "my-bucket", using: "s3"
end
```

The result is `<name>-<timestamp>.sql.tar.gz.gpg`. The key file is a public
key export (`gpg --export you@example.com > backup_public.gpg`). Only the
holder of the private key can read the backups.

Decrypt a backup:

```
electric_sheep decrypt -k private.gpg backup.sql.tar.gz.gpg backup.sql.tar.gz
```

The private key file must be exported without passphrase for this command
(`gpg --export-secret-keys`).

## Encrypting secrets in the Sheepfile

Passwords, access keys and private key contents can be stored encrypted.

1. Declare the private key used to read them:

   ```ruby
   decrypt with: "/etc/electric_sheep/private.gpg"
   ```

2. Encrypt a value with the matching public key:

   ```
   electric_sheep encrypt -k backup_public.gpg 'my database password'
   ```

   It prints a compact cipher (one block of text). Use `-a` for standard ASCII
   armor.

3. Paste it into the Sheepfile:

   ```ruby
   mysql_dump user: "backup", password: encrypted("hQEMA5gb42cxCFIz...")
   ```

`encrypted(...)` is accepted by: command `password` options, the S3
`secret_key`, email `with:` values, and host/job `private_key_data`. Values are
decrypted just before use and masked in verbose logs.

## SSH keys inline

```ruby
host "web", hostname: "web.example.com",
     private_key_data: encrypted("hQEM...")
```

Produce the cipher with `electric_sheep encrypt -k public.gpg "$(cat ~/.ssh/id_ed25519)"`.

## Good practice

- Keep the private GPG key off the machines holding backups when possible.
- Restrict permissions of the Sheepfile and key files (`chmod 600`).
- Do not commit plaintext secrets.
