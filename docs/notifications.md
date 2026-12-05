# Notifications

Notifiers run after a job completes, whether it succeeded or failed. A failing
notifier is logged but does not change the job status. Available notifiers:
`email`, `webhook` and `ping`.

```ruby
notify via: "email", from: "sheep@example.com", to: "ops@example.com",
       using: :smtp,
       with: { address: "smtp.example.com", port: 587,
               user_name: "sheep", password: encrypted("hQEM..."),
               enable_starttls_auto: true }
```

## Notification conditions

Every notifier accepts the `on:` option, which tells when it fires:

| Value | Notifies |
|---|---|
| `:always` | After every run (default). |
| `:failure` | Only when the job failed. |
| `:success` | Only when the job succeeded. |
| `:change` | When the status differs from the previous run (first failure, then recovery). Notifies on the first run too. |

Any other value is a validation error.

```ruby
notify via: "email", from: "sheep@example.com", to: "ops@example.com",
       using: :sendmail, on: :failure
notify via: "webhook", url: "https://hooks.example.com/x", on: :change
```

For `:change`, the last status of each job is stored on the master, in
`<working directory>/<job id>/.last_status` (`$HOME/.electric_sheep` by
default). If the file cannot be read or written, the previous status is
considered unknown and the notifier fires.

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

## webhook

POSTs a JSON payload to an HTTP(S) endpoint. A response other than 2xx is
reported as an error.

| Option | Required | Default | Description |
|---|---|---|---|
| `url` | yes | | Endpoint, `http://` or `https://`. |
| `format` | no | `generic` | `generic`, `slack`, `discord` or `teams`. |
| `headers` | no | | Hash of extra HTTP headers; values may be `encrypted(...)` (e.g. a bearer token). |
| `timeout` | no | `10` | Connection and read timeout, in seconds. |
| `on` | no | `:always` | See [conditions](#notification-conditions). |

Formats:

- `generic`: the full JSON document described below.
- `slack`: `{"text": "..."}`. Also works with Mattermost, Google Chat and
  Rocket.Chat.
- `discord`: `{"content": "..."}`.
- `teams`: a legacy `MessageCard` with `summary` and `text`.

The text is `Backup completed successfully: <job name> on <hostname> in 12.3
seconds` or `Backup FAILED: ...`.

```ruby
notify via: "webhook", url: "https://hooks.slack.com/services/T000/B000/XXXX",
       format: "slack", on: :failure

notify via: "webhook", url: "https://api.example.com/backups",
       headers: { "Authorization" => encrypted("hQEM...") }, timeout: 5
```

Generic payload (keys without a value are omitted):

```json
{
  "job": "mysql",
  "description": "Production database",
  "status": "success",
  "started_at": "2024-01-31T03:30:00Z",
  "duration": 12.3,
  "hostname": "master",
  "version": "0.7.0",
  "text": "Backup completed successfully: mysql on master in 12.3 seconds",
  "product": { "name": "shop-20240131-033000.sql.tar.gz.gpg", "size": 1048576 }
}
```

`status` is `success` or `failed`; `product` describes the last resource
produced by the job.

## ping

A "dead man's switch" for [healthchecks.io](https://healthchecks.io),
[Uptime Kuma](https://github.com/louislam/uptime-kuma) (push monitors),
Cronitor and similar services. It sends an HTTP GET to `url` after a
successful run and to `failure_url` (default: `url` followed by `/fail`) after
a failed one. No job details are sent.

| Option | Required | Default | Description |
|---|---|---|---|
| `url` | yes | | URL pinged on success. |
| `failure_url` | no | `<url>/fail` | URL pinged on failure. |
| `timeout` | no | `10` | Timeout in seconds. |
| `on` | no | `:always` | Keep the default, see below. |

```ruby
notify via: "ping", url: "https://hc-ping.com/your-uuid"
# Uptime Kuma push monitor
notify via: "ping", url: "https://kuma.example.com/api/push/abc?status=up",
       failure_url: "https://kuma.example.com/api/push/abc?status=down"
```

Why use it next to e-mail: an e-mail or a webhook can only be sent when
Electric Sheep runs. If the scheduler is stopped, the master is down or the
job is never triggered, nothing is sent and the silence looks like success.
With a ping, the monitoring service expects a call at every run and alerts you
when it does **not** arrive within the expected period.

Keep `on: :always` (the default): with `on: :failure` the monitor would never
receive success pings and would raise a false alarm, and with `on: :success`
failures would only be detected after the grace period.
