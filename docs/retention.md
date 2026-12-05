# Retention

Backups accumulate at the destination. The `keep:` option of `copy` and `move`
prunes the old ones after the transfer, for every transport.

```ruby
move to: "my-bucket/web", using: "s3", keep: { last: 3, daily: 7, weekly: 4, monthly: 6 }
copy to: "store", using: "scp", as: "backup", keep: 10
```

## Options

`keep: 10` is a shortcut for `keep: { last: 10 }`.

| Key | Keeps |
|---|---|
| `last` | The N most recent backups. |
| `daily` | The newest backup of each of the N most recent days that have one. |
| `weekly` | The newest backup of each of the N most recent ISO weeks that have one. |
| `monthly` | The newest backup of each of the N most recent months that have one. |

Counts must be positive integers, keys other than `last`, `daily`, `weekly` and
`monthly` are rejected, and an empty `keep` is invalid. Days, weeks and months
are counted among those having a backup, not on the calendar, so a gap in the
backups does not shorten the history that is kept.

The rules are combined (grandfather-father-son): a backup is kept as soon as
one rule keeps it, and the others are deleted.

## What is considered

- Only the entries of the destination directory with the same basename and
  extension as the transferred file, and a timestamp in their name
  (`<basename>-<YYYYmmdd-HHMMSS><extension>`), are candidates. Other files in
  the directory are never touched.
- The ages are read from the timestamp in the name, not from file dates.
- The backup that was just transferred (the newest one) is always kept.
- A failure to list or delete old backups is only logged: the job does not
  fail because of it.

## Notes

- Use a distinct destination directory per kind of backup when basenames could
  collide.
- Pruning only happens after a transfer: a job that stops running never cleans
  up on its own. Combine it with a [`ping`](notifications.md#ping) monitor.
