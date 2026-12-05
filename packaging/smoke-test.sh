#!/usr/bin/env bash
# Runs inside a pristine container of the target distribution.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

step() { echo "--- $*"; }

step "Installing $DEB with apt (checks Depends are satisfiable)"
apt-get update -qq
apt-get install -y -qq "$DEB" >/dev/null

step "Embedded Ruby and native extensions"
/opt/electric_sheep/embedded/bin/ruby -ropenssl -rpsych -rzlib -rfiddle -e \
  'puts RUBY_DESCRIPTION; puts OpenSSL::OPENSSL_LIBRARY_VERSION'
for lib in $(find /opt/electric_sheep -name '*.so'); do
  if ldd "$lib" | grep -q 'not found'; then
    echo "Unresolved library in $lib:"; ldd "$lib" | grep 'not found'; exit 1
  fi
done

step "CLI"
electric_sheep version
electric_sheep help >/dev/null
# Native gems used by SSH key handling must load
/usr/bin/electric_sheep help work >/dev/null

step "SSH keys of every supported type are accepted"
work=$(mktemp -d); cd "$work"
for args in "-t ed25519" "-t ecdsa" "-t rsa" "-t rsa -m PEM"; do
  rm -f k k.pub; ssh-keygen -q $args -N '' -f k
  BUNDLE_GEMFILE=/opt/electric_sheep/app/Gemfile BUNDLE_PATH=/opt/electric_sheep/vendor/bundle \
    BUNDLE_DEPLOYMENT=true BUNDLE_WITHOUT=development:test \
    /opt/electric_sheep/embedded/bin/ruby -rbundler/setup -relectric_sheep -e \
    'ElectricSheep::Interactors::SshInteractor::PrivateKey.validate!(File.read("k"))'
  echo "ok: ssh-keygen $args"
done

step "Running a local backup job (tar_gz + GPG encryption)"
export GNUPGHOME="$work/gnupg"; mkdir -m 700 "$GNUPGHOME"
gpg --batch --quiet --passphrase '' --quick-gen-key 'Smoke Test <smoke@test.invalid>' default default never
gpg --batch --export --armor smoke@test.invalid > public.asc
mkdir -p data/sub && echo "precious" > data/sub/file.txt
cat > Sheepfile <<SHEEP
working_directory "$work/backups"
encrypt with: "$work/public.asc"
job "smoke" do
  resource "directory", path: "$work/data"
  locally do
    tar_gz
    encrypt delete_source: true
  end
end
SHEEP
electric_sheep work -c Sheepfile
archive=$(find "$work/backups" -name 'data-*.tar.gz.gpg' | head -n1)
[ -n "$archive" ] || { echo "No encrypted archive produced"; find "$work/backups"; exit 1; }
gpg --batch --quiet --decrypt "$archive" | tar -xzO data/sub/file.txt | grep -q precious
echo "ok: $archive decrypts to the original data"

step "Encrypting a secret with the CLI"
electric_sheep encrypt -k public.asc "s3cr3t" | grep -q .

step "A missing tool fails the job with a clear error"
command -v age >/dev/null 2>&1 && { echo "age must not be installed for this check"; exit 1; }
cat > Sheepfile.missing <<SHEEP
working_directory "$work/backups"
job "missing-tool" do
  resource "directory", path: "$work/data"
  locally do
    age_encrypt recipients: "age1qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq"
  end
end
SHEEP
if electric_sheep work -c Sheepfile.missing > missing.log 2>&1; then
  echo "The job should have failed"; cat missing.log; exit 1
fi
grep -q 'Missing tool "age" on host "localhost" (Debian/Ubuntu package: age)' missing.log \
  || { echo "Unexpected output:"; cat missing.log; exit 1; }
echo "ok: missing tool reported"

if [ -n "${TARGET_HOST:-}" ]; then
  step "Remote job over SSH on $TARGET_HOST (mysql_dump + tar_gz + scp)"
  install -m 600 /tmp/target_key "$work/id_ed25519"
  cat > Sheepfile.remote <<SHEEP
working_directory "$work/backups"
ssh known_hosts: "$work/known_hosts"
host "target", hostname: "$TARGET_HOST", private_key: "$work/id_ed25519"
job "remote" do
  resource "database", name: "control *db", host: "target"
  remotely as: "sheep" do
    mysql_dump user: "operator", password: "pseudorandom"
    tar_gz delete_source: true
  end
  move to: "localhost", using: "scp", as: "sheep"
end
SHEEP
  electric_sheep work -c Sheepfile.remote
  dump=$(find "$work/backups" -name 'control *db-*.tar.gz' | head -n1)
  [ -n "$dump" ] || { echo "No dump retrieved"; find "$work/backups"; exit 1; }
  tar -xzOf "$dump" | grep -q "CREATE TABLE" || { echo "Dump looks empty"; exit 1; }
  grep -q "$TARGET_HOST" "$work/known_hosts" || { echo "Host key not recorded"; exit 1; }
  echo "ok: $(basename "$dump") retrieved, host key recorded"
fi

step "Removing and purging the package"
apt-get purge -y -qq electric-sheep >/dev/null
[ ! -e /opt/electric_sheep ] || { echo "/opt/electric_sheep left behind"; ls -R /opt/electric_sheep | head; exit 1; }
[ ! -e /usr/bin/electric_sheep ] || { echo "/usr/bin/electric_sheep left behind"; exit 1; }
echo "Smoke test passed"
