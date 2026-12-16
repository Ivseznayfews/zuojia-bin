#!/usr/bin/env bash
set -euo pipefail

# Compatibility entry point. Never combine a build and signing in one environment.
echo 'This command now produces only an unsigned artifact. Sign separately on a trusted runner.' >&2
exec bash "$(dirname -- "${BASH_SOURCE[0]}")/build-package.sh" "$@"
