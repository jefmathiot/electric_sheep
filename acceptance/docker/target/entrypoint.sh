#!/bin/bash
# Starts the database services, loads the fixtures, then runs sshd in the
# foreground (PID 1).
set -euo pipefail

service mariadb start
service postgresql start
gosu_mongo() { su -s /bin/bash mongodb -c "$*"; }
gosu_mongo "mongod --fork --bind_ip 127.0.0.1 --dbpath /var/lib/mongodb --logpath /var/log/mongodb/mongod.log"

redis-server --daemonize yes --bind 127.0.0.1 --port 6379 --save '' --dir /tmp --logfile /var/log/redis-acceptance.log

/usr/local/bin/fixtures.sh
touch /run/fixtures-ready

exec /usr/sbin/sshd -D -e
