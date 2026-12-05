# SSH

Electric Sheep talks to remote hosts with net-ssh 8. It supports Ed25519, ECDSA
and RSA keys, in OpenSSH or PEM format, and works with recent OpenSSH servers
(rsa-sha2 signatures, curve25519 key exchange).

Private keys must **not** be passphrase-protected.

## Choosing the key

For a connection to a host, the first available source wins:

1. host `private_key_data`
2. host `private_key`
3. job `private_key_data`
4. job `private_key`
5. defaults: `~/.ssh/id_ed25519`, `~/.ssh/id_ecdsa`, then `~/.ssh/id_rsa`

```ruby
host "web", hostname: "web.example.com", private_key: "~/.ssh/web_ed25519"
host "db",  hostname: "db.example.com"          # default keys

job "mixed", private_key: "~/.ssh/job_key" do ... end
```

A dedicated, passphrase-less key per backup user is recommended, with an
`authorized_keys` entry restricted if possible.

## Host key checking

Configure with the `ssh` verb:

```ruby
ssh host_key_checking: "strict", known_hosts: "~/.ssh/known_hosts"
```

| Mode | Behaviour |
|---|---|
| `standard` (default) | Unknown hosts are accepted and added to `known_hosts`; a changed key is rejected. |
| `strict` | Only hosts already present in `known_hosts` are accepted. |

Populate `known_hosts` for every declared host with:

```
electric_sheep hostkeys          # asks for confirmation
electric_sheep hostkeys -y       # no confirmation
```

It uses `ssh-keyscan` and replaces existing entries of those hosts, so run it
only when you trust the network at that moment.

## Users and working directory

Commands run via `remotely as: "user"`, and `scp` takes `as:`. The user needs
write access to the host working directory (`$HOME/.electric_sheep` by default).

## Troubleshooting

- Authentication failure: check the key is unprotected, readable, and in
  `authorized_keys` of the target user.
- Host key mismatch: verify the change, then run `electric_sheep hostkeys`.
- Use `-v` to see the debug log.
