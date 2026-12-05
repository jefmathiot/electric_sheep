# Encryption

Electric Sheep encrypts in two distinct places:

1. **Backups**, with `encrypt` (GPG) or `age_encrypt` (age). See part 1.
2. **Secrets in the Sheepfile** (passwords, keys), with GPG only. See part 2.

## Part 1: encrypting backups

### GPG or age?

| | `age_encrypt` (age) | `encrypt` (GPG) |
|---|---|---|
| Keys | Short, one line (`age1...`) | PGP key export |
| Keyring | None | Temporary keyring built from the key file |
| SSH public keys as recipients | Yes | No |
| Existing PGP infrastructure | No | Yes |
| Decrypt with Electric Sheep CLI | No, use the `age` binary | Yes (`electric_sheep decrypt`) |
| Secrets in the Sheepfile (`encrypted(...)`) | No | Yes |

Choose age for new setups: it is simple, modern and needs no keyring. Choose
GPG if you already have PGP keys and tooling. GPG is also the only option for
`encrypted(...)` / `decrypt with:` (part 2); you can use age for the backups
and GPG for the secrets in the same Sheepfile.

### Encrypting with GPG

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

### Encrypting with age

#### Install age

`age_encrypt` runs the `age` binary on the host where the command runs: the
remote host inside a `remotely` block, the master inside `locally`.

```
sudo apt install age
```

If it is missing, the job fails before running with an error like
`Missing tool "age" on host "db" (Debian/Ubuntu package: age)`.

#### Generate a key pair

```
age-keygen -o key.txt
# Public key: age1ql3z7hjy54pw3hyww5ayyfg7zqgvc7w3j2elw8zmrj2kg5sfn9aqmcac8p
age-keygen -y key.txt     # prints the public key again
```

`key.txt` is the identity (private key); the `age1...` string is the public
key, also called a recipient. Encrypting needs only recipients, so **keep the
identity off the backup hosts and off the master**: store it offline or in a
password manager. If you lose it, the backups cannot be recovered.

#### Encrypt in a job

```ruby
age_encrypt recipients: "age1ql3z7hjy54pw3hyww5ayyfg7zqgvc7w3j2elw8zmrj2kg5sfn9aqmcac8p",
            delete_source: true
```

At least one of `recipients` or `recipients_file` is required; otherwise the
job fails with `age_encrypt requires at least one of the "recipients" or
"recipients_file" options`. See [commands](commands.md#age_encrypt) for the
option table.

The output name is the input name with `.age` appended, so
`dump.sql.tar.zst` becomes `dump.sql.tar.zst.age` and the original format
stays visible.

#### Several recipients

Any recipient can decrypt. Typical setup: an ops key plus an offline recovery
key.

```ruby
age_encrypt recipients: ["age1ops...", "age1recovery..."], delete_source: true
```

For a longer or shared list, use a file with one recipient per line (`#`
comments allowed). The path is read on the host where the command runs, so it
must exist on the remote host in a `remotely` block:

```ruby
age_encrypt recipients_file: "/etc/electric_sheep/age_recipients.txt"
```

`recipients` and `recipients_file` can be combined.

#### SSH public keys as recipients

`ssh-ed25519` and `ssh-rsa` public keys are valid recipients, so you can reuse
an existing SSH key pair and have nothing new to store:

```ruby
age_encrypt recipients: "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAA... ops@example.com"
```

Decrypt with the matching SSH private key:

```
age -d -i ~/.ssh/id_ed25519 -o dump.sql.tar.zst dump.sql.tar.zst.age
```

#### Options: armor and delete_source

- `armor: true` writes ASCII-armored (text) output instead of binary. The file
  is larger but safe to paste or mail. The name still ends with `.age`.
- `delete_source: true` removes the unencrypted input once encrypted, as for
  the other commands. Use it so no plaintext copy is left on the host.

#### Complete example

```ruby
defaults_for transport: "s3",
  access_key_id: "...", secret_key: "...",
  endpoint: "https://s3.fr-par.scw.cloud", region: "fr-par"

job "db" do
  resource "database", name: "app", host: "db"
  remotely as: "backup" do
    mysql_dump
    tar_zstd delete_source: true
    age_encrypt recipients: ["age1ops...", "age1recovery..."],
                delete_source: true
  end
  move to: "my-bucket/db", using: "s3", keep: { daily: 7, weekly: 4 }
end
```

The uploaded file is `app-<timestamp>.sql.tar.zst.age`, and no plaintext
remains on the host. To keep the S3 secret out of the
Sheepfile, see part 2.

#### Restore

Electric Sheep has no `decrypt` command for age (the `decrypt` CLI is GPG
only): use the `age` binary on the machine holding the identity.

```
# 1. Download the backup from your storage, then decrypt it
age -d -i key.txt -o app.sql.tar.zst app.sql.tar.zst.age

# 2. Extract it
tar --zstd -xf app.sql.tar.zst          # archive of the dump
# or, for a bare zstd file: zstd -d app.sql.zst
```

If the backup was armored, the same `age -d` command works.

## Part 2: encrypting secrets in the Sheepfile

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

- Keep the private GPG (or age) key off the machines holding backups when possible.
- Restrict permissions of the Sheepfile and key files (`chmod 600`).
- Do not commit plaintext secrets.
