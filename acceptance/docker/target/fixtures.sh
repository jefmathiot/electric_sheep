#!/bin/bash
# Idempotent test fixtures. The database names deliberately contain special
# characters (asterisk, whitespace) to ensure Electric Sheep escapes them.
set -euo pipefail

wait_for() {
  for _ in $(seq 1 60); do
    if "$@" > /dev/null 2>&1; then return 0; fi
    sleep 1
  done
  echo "timeout waiting for: $*" >&2
  return 1
}

wait_for mariadb --user=root -e 'SELECT 1'
wait_for su postgres -c 'psql -c "SELECT 1"'
wait_for redis-cli ping
wait_for mongosh --quiet --eval 'db.runCommand({ping: 1})'

# MariaDB (root authenticates through the unix socket)
mariadb --user=root <<SQL
SET sql_mode='ANSI_QUOTES';
DROP DATABASE IF EXISTS "control *db";
CREATE DATABASE "control *db";
CREATE USER IF NOT EXISTS 'operator'@'localhost' IDENTIFIED BY 'pseudorandom';
GRANT ALL PRIVILEGES ON "control *db".* TO 'operator'@'localhost';
CREATE TABLE "control *db".table1(
  id INT NOT NULL AUTO_INCREMENT,
  value CHAR(1) NOT NULL,
  PRIMARY KEY(id)
);
CREATE TABLE "control *db".table2(
  id INT NOT NULL AUTO_INCREMENT,
  value CHAR(1) NOT NULL,
  PRIMARY KEY(id)
);
INSERT INTO "control *db".table1(value) VALUES ('A'),('A'),('A'),('A'),('A'),
  ('A'),('A'),('A'),('A'),('A');
INSERT INTO "control *db".table2(value) VALUES ('A'),('A'),('A'),('A'),('A'),
  ('A'),('A'),('A'),('A'),('A');
DELIMITER //
CREATE DEFINER = 'operator'@'localhost' PROCEDURE "control *db".count_table1()
BEGIN
  SELECT COUNT(*) FROM table1;
END//
CREATE DEFINER = 'operator'@'localhost' TRIGGER "control *db".table1_before_insert
  BEFORE INSERT ON "control *db".table1
  FOR EACH ROW SET NEW.value = UPPER(NEW.value)//
DELIMITER ;
FLUSH PRIVILEGES;
SQL

# PostgreSQL (the name cannot contain whitespace on the command line tools
# we use, so only an asterisk here)
su postgres -c 'psql -v ON_ERROR_STOP=1' <<'SQL'
DROP DATABASE IF EXISTS "control*db";
DROP ROLE IF EXISTS operator;
CREATE ROLE operator LOGIN PASSWORD 'pseudorandom';
CREATE DATABASE "control*db";
GRANT CONNECT ON DATABASE "control*db" TO operator;
SQL
su postgres -c 'psql -v ON_ERROR_STOP=1 -d "control*db"' <<'SQL'
GRANT USAGE ON SCHEMA public TO operator;
CREATE TABLE table1 (id serial PRIMARY KEY, value char(1));
CREATE TABLE table2 (id serial PRIMARY KEY, value char(1));
INSERT INTO table1(value) SELECT 'A' FROM generate_series(1, 10);
INSERT INTO table2(value) SELECT 'A' FROM generate_series(1, 10);
GRANT SELECT ON ALL SEQUENCES IN SCHEMA public TO operator;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO operator;
SQL

# MongoDB (no auth enabled; the operator user is kept for parity)
mongosh --quiet <<'JS'
const d = db.getSiblingDB('control*db');
d.dropDatabase();
d.data.insertOne({pi: 3.14});
d.createUser({user: 'operator', pwd: 'pseudorandom', roles: ['read']});
// Database dumped by the runner feature
db.getSiblingDB('controldb').dropDatabase();
db.getSiblingDB('controldb').data.insertOne({pi: 3.14});
JS

# Redis
redis-cli flushall > /dev/null
for i in $(seq 1 20); do redis-cli set "key:$i" "value $i" > /dev/null; done
redis-cli rpush list a b c > /dev/null
