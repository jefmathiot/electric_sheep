# Remote host used by the Electric Sheep acceptance tests: sshd + MariaDB +
# PostgreSQL + MongoDB. Test-only image, never expose it publicly.
FROM debian:bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive \
    MONGO_VERSION=8.0

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      ca-certificates curl gnupg openssh-server sudo tar gzip procps \
      zstd rsync age redis-server redis-tools \
      mariadb-server mariadb-client \
      postgresql postgresql-client \
 && curl -fsSL https://pgp.mongodb.com/server-${MONGO_VERSION}.asc \
      | gpg --dearmor -o /usr/share/keyrings/mongodb-server-${MONGO_VERSION}.gpg \
 && echo "deb [signed-by=/usr/share/keyrings/mongodb-server-${MONGO_VERSION}.gpg] https://repo.mongodb.org/apt/debian bookworm/mongodb-org/${MONGO_VERSION} main" \
      > /etc/apt/sources.list.d/mongodb-org.list \
 && apt-get update \
 && apt-get install -y --no-install-recommends \
      mongodb-org-server mongodb-org-tools mongodb-mongosh \
 && rm -rf /var/lib/apt/lists/*

# Unprivileged user used by the tests, allowed to sudo to postgres only.
RUN useradd --create-home --shell /bin/bash sheep \
 && passwd -l sheep \
 && echo 'sheep ALL=(postgres) NOPASSWD: ALL' > /etc/sudoers.d/sheep \
 && chmod 0440 /etc/sudoers.d/sheep \
 && mkdir -p /home/sheep/.ssh \
 && chmod 700 /home/sheep/.ssh

COPY ssh/*.pub /tmp/keys/
RUN cat /tmp/keys/*.pub > /home/sheep/.ssh/authorized_keys \
 && chown -R sheep:sheep /home/sheep/.ssh \
 && chmod 600 /home/sheep/.ssh/authorized_keys \
 && rm -rf /tmp/keys

# sshd: public key authentication only
RUN mkdir -p /run/sshd \
 && printf '%s\n' \
      'Port 22' \
      'PasswordAuthentication no' \
      'KbdInteractiveAuthentication no' \
      'PermitRootLogin no' \
      'PubkeyAuthentication yes' \
      'AllowUsers sheep' \
      > /etc/ssh/sshd_config.d/acceptance.conf

# PostgreSQL: password auth over TCP, peer over the unix socket (default)
RUN mkdir -p /var/lib/mongodb /var/log/mongodb \
 && chown -R mongodb:mongodb /var/lib/mongodb /var/log/mongodb

COPY docker/target/fixtures.sh docker/target/entrypoint.sh docker/target/healthcheck.sh /usr/local/bin/
RUN chmod +x /usr/local/bin/fixtures.sh /usr/local/bin/entrypoint.sh /usr/local/bin/healthcheck.sh

EXPOSE 22
HEALTHCHECK --interval=3s --timeout=5s --start-period=10s --retries=40 \
  CMD /usr/local/bin/healthcheck.sh
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
