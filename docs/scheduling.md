# Scheduling

Schedules only matter to the master (`electric_sheep start`). `electric_sheep
work` runs every job immediately, scheduled or not. A job without any
schedule is never run by the master.

A job may have several schedules; it runs when any of them is due. Times
use the master's local time zone.

```ruby
schedule :daily, at: "02:30"
schedule :weekly, on: "sunday", at: "04:00"
```

| Schedule | Options | Behaviour |
|---|---|---|
| `:hourly` | `past:` minutes (default 0) | Every hour, at `past` minutes. |
| `:daily` | `at: "HH:MM"` | Every day at that time (midnight if omitted). |
| `:weekly` | `on:` (required), `at:` | `on` is a lowercase day name: `sunday` ... `saturday`. |
| `:monthly` | `every:` day of month (default 1), `at:` | Day is capped to the length of the month. |
| `:cron` | `expression:` (required) | Standard 5-field cron, parsed by the `fugit` gem. |

```ruby
schedule :hourly, past: 15
schedule :monthly, every: 15, at: "01:00"
schedule :cron, expression: "*/10 8-18 * * mon-fri"
```

An invalid cron expression raises an error when the Sheepfile is loaded.

## Running the master

```
electric_sheep start --daemon --workers 2 --config /etc/electric_sheep/Sheepfile
```

`--workers` is the maximum number of jobs running in parallel (default 1).
The master checks for due jobs every second. Use `electric_sheep restart`
after changing the Sheepfile, since it is only read at startup.
