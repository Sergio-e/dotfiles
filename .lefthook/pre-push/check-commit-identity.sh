#!/usr/bin/env bash
# Lefthook pre-push entry point: forwards Git's outgoing ref lines on stdin to
# tests/check-commit-identity.sh so every pushed branch/ref is checked.

set -euo pipefail

repo_root="$(git rev-parse --show-toplevel)"
exec bash "$repo_root/tests/check-commit-identity.sh" "$@"
