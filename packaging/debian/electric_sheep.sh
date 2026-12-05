#!/bin/sh
# Wrapper installed by the electric-sheep package.
PREFIX=/opt/electric_sheep
export BUNDLE_GEMFILE="$PREFIX/app/Gemfile"
export BUNDLE_PATH="$PREFIX/vendor/bundle"
export BUNDLE_DEPLOYMENT=true
export BUNDLE_WITHOUT=development:test
export BUNDLE_FROZEN=true
export ELECTRIC_SHEEP_REVISION="${ELECTRIC_SHEEP_REVISION:-@REVISION@}"
# Do not let user or system Ruby settings leak into the embedded interpreter
unset RUBYOPT RUBYLIB GEM_HOME GEM_PATH BUNDLE_APP_CONFIG BUNDLE_BIN_PATH
exec "$PREFIX/embedded/bin/ruby" -rbundler/setup "$PREFIX/app/bin/electric_sheep" "$@"
