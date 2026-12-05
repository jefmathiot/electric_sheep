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

Releases are published by the `Release` workflow when a version tag is pushed.

1. Update `lib/electric_sheep/version.rb` and `CHANGELOG.md`, in a reviewed
   commit merged on `master`:
   - pre-releases use a suffix: `0.7.0.rc1`, `0.7.0.beta2`… They are
     published as GitHub pre-releases, and their Debian version (`0.7.0~rc1`)
     sorts before the final one, so `0.7.0` upgrades `0.7.0~rc1`;
   - the changelog section is named after the version without its suffix
     (`## 0.7.0 - Unreleased` is enough for `0.7.0.rc1`); a final release
     needs a dated section (`## 0.7.0 - 2026-12-20`).
2. Check locally (optional, the workflow does it as well):

   ```
   packaging/release-notes.sh v0.7.0.rc1
   ```

3. Tag and push:

   ```
   git tag v0.7.0.rc1
   git push origin v0.7.0.rc1
   ```

The workflow then:

1. checks that the tag matches the version and the changelog (it stops
   immediately otherwise);
2. runs the CI workflow (unit tests, lint, build and install test of every
   package) and the acceptance tests;
3. creates the GitHub release with the packages built and tested in step 2,
   a `SHA256SUMS` file, and the changelog section as release notes.

A failed release can be retried by deleting the tag (and the release if it was
created), fixing the problem on `master`, and pushing the tag again.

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
