# Development

## Setup

Requires the Ruby version pinned in `.ruby-version` (4.0). The same version
is used by the CI and embedded in the packages: `packaging/build.sh` refuses to
build if `RUBY_VERSION` in `packaging/Dockerfile` differs from `.ruby-version`.

```
bundle install
```

## Tests

```
bundle exec rake test       # unit tests (minitest, spec/**/*_spec.rb)
bundle exec rubocop         # style
bundle exec rake            # both
```

## Acceptance tests

The `features/` directory holds Cucumber scenarios that run the real CLI against
Docker containers (SSH server and databases). They use the Sheepfiles in
`acceptance/`. Docker is required:

```
acceptance/run.sh
```

## Packaging

Debian and Ubuntu packages are built inside Docker, embedding Ruby:

```
packaging/build.sh <distribution>   # debian-12, debian-13, ubuntu-22.04, ubuntu-24.04
packaging/build.sh all
packaging/test.sh <distribution>    # install in a clean container and smoke-test
```

Output: `packaging/dist/electric-sheep_<version>-1~<codename>_amd64.deb`.

## Release

1. Update `lib/electric_sheep/version.rb` and `CHANGELOG.md`.
2. Run unit and acceptance tests.
3. Build every package with `packaging/build.sh all` and run `packaging/test.sh`
   for each.
4. Tag the version (`vX.Y.Z`), push, and publish the gem (`bundle exec rake
   release`) and the `.deb` files.

## Code layout

| Path | Content |
|---|---|
| `lib/electric_sheep/cli.rb` | Thor CLI |
| `lib/electric_sheep/dsl.rb` | Sheepfile DSL |
| `lib/electric_sheep/metadata/` | Configuration objects (hosts, jobs, schedules) |
| `lib/electric_sheep/commands/` | Commands |
| `lib/electric_sheep/transports/` | `scp`, `s3` |
| `lib/electric_sheep/notifiers/` | `email` |
| `lib/electric_sheep/interactors/` | SSH and local execution |
