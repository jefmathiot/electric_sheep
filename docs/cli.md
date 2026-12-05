# Command line

```
electric_sheep [COMMAND] [OPTIONS]
```

The default command is `work`.

## Commands

| Command | Description |
|---|---|
| `work` | Process all jobs once, in sequence (default). Ignores schedules. |
| `start` | Start the master, which runs jobs when their schedule expires. |
| `stop` | Stop the master identified by the pidfile. |
| `restart` | Stop then start the master. |
| `encrypt SECRET` | Encrypt a string with a GPG public key. |
| `decrypt INPUT OUTPUT` | Decrypt a file with a GPG private key. |
| `hostkeys` | Fetch SSH host keys of all declared hosts into `known_hosts`. |
| `version` | Print the version and git revision. |

## Options

| Option | Alias | Commands | Default | Description |
|---|---|---|---|---|
| `--config` | `-c` | work, start, restart, hostkeys | `./Sheepfile` | Path to the Sheepfile. |
| `--verbose` | `-v` | all but version | false | Debug logging. |
| `--job` | `-j` | work | all jobs | Run a single job by id. |
| `--daemon` | `-d` | start | false | Run in the background. |
| `--workers` | `-w` | start, restart | 1 | Max parallel jobs. |
| `--pidfile` | `-f` | start, stop, restart | `./electric_sheep.pid` | Pid file. |
| `--logfile` | `-l` | start, stop, restart | `./electric_sheep.log` | Log file of the master. |
| `--yes` | `-y` | hostkeys | false | Do not ask for confirmation. |
| `--key` | `-k` | encrypt, decrypt | required | GPG public (encrypt) or private (decrypt) key file. |
| `--standard-armor` | `-a` | encrypt | false | Output standard ASCII armor instead of the compact form. |

`work` logs to standard output and exits non-zero when a job fails. `start`
logs to the log file.

## Examples

```
electric_sheep work -j web-db -v
electric_sheep start -d -w 2 -c /etc/electric_sheep/Sheepfile
electric_sheep stop
electric_sheep encrypt -k backup_public.gpg 'my password'
electric_sheep decrypt -k private.gpg backup.tar.gz.gpg backup.tar.gz
electric_sheep hostkeys -y
```
