# Notifications

Notifiers run after a job completes, whether it succeeded or failed. A failing
notifier is logged but does not change the job status.

```ruby
notify via: "email", from: "sheep@example.com", to: "ops@example.com",
       using: :smtp,
       with: { address: "smtp.example.com", port: 587,
               user_name: "sheep", password: encrypted("hQEM..."),
               enable_starttls_auto: true }
```

## email

| Option | Required | Description |
|---|---|---|
| `from` | yes | Sender address. |
| `to` | yes | Recipient address (or list, as accepted by Mail). |
| `using` | yes | Mail delivery method: `:smtp`, `:sendmail`, `:file`, `:test`... |
| `with` | no | Hash of delivery options for that method. Keys are symbolized; values may be `encrypted(...)`. |

The e-mail is HTML. The subject is `Backup successful: <job name>` or
`BACKUP FAILED: <job name>`, and the body lists the steps, durations and
resource sizes.

Sendmail:

```ruby
notify via: "email", from: "sheep@host", to: "ops@example.com", using: :sendmail
```

Share the settings between jobs:

```ruby
defaults_for notifier: "email", from: "sheep@example.com",
             to: "ops@example.com", using: :sendmail
job "a" do
  ...
  notify via: "email"
end
```
