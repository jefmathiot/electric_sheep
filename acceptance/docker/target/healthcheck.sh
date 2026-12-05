#!/bin/bash
set -euo pipefail
test -f /run/fixtures-ready
pgrep -x sshd > /dev/null
