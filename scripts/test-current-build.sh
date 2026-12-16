#!/usr/bin/env bash
set -euo pipefail

# CI tests and release builds must enforce the same package checks.
exec bash "$(dirname -- "${BASH_SOURCE[0]}")/build-package.sh" "$@"
