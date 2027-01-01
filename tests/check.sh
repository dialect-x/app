#!/usr/bin/env bash
# Runs application checks from an independent checkout with the installed dX command.
set -euCo pipefail
cd -- "$(dirname -- "$0")/.."
dx fmt --check .
dx lint --workspace . --deny-warnings app
dx test
for suite in project batch-plan codec compression directory formats json-directory line-count log-filter median web-echo web-fetch; do
  printf 'Checking %s\n' "$suite"
  bash "tests/$suite.sh"
done
node tests/supervise.mjs
echo 'Application checks passed.'
