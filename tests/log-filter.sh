#!/usr/bin/env bash
# Checks timestamp filtering at UTC boundaries.
set -euCo pipefail
unset CDPATH
cd -- "$(dirname -- "$0")/.."
work=$(mktemp -d)
work=$(cd "$work" && pwd)
trap 'rm -rf -- "$work"' EXIT
export DX_CACHE_DIR=$work/cache
mkdir "$work/bin"
printf '%s\n' '#!/bin/sh' 'echo node >> "${0%/*}/calls"' 'exit 45' > "$work/bin/node"
chmod +x "$work/bin/node"
export PATH="$work/bin:$PATH"
dx build app/log-filter.dx -o "$work/log-filter.wasm"
cd "$work"

run() {
  local command=$1 expected=$2 error=$3 status=0
  shift 3
  wasmtime run -W timeout=15s "$command.wasm" "$@" >| out 2>| err || status=$?
  if (( status != expected )); then
    echo "$command $* returned $status, expected $expected" >&2
    cat err >&2
    exit 1
  fi
  if [[ -n $error ]]; then printf '%s\n' "$error" | cmp - err
  else [[ ! -s err ]]; fi
}

# The UTC columns were checked independently with Temporal.Instant.
separator=
while read -r stamp utc; do
  printf '%s%s\t event 🍋' "$separator" "$stamp" >> log
  printf '%s\t event 🍋\n' "$utc" >> normalized
  separator=$'\r\n'
done <<'TIMES'
0000-02-29T00:00:00Z 0000-02-29T00:00:00Z
1900-03-01T00:00:00+00:01 1900-02-28T23:59:00Z
1969-12-31T23:59:59.999999999Z 1969-12-31T23:59:59.999999999Z
1970-01-01T05:45:00+05:45 1970-01-01T00:00:00Z
2000-02-29T23:59:59.1-07:00 2000-03-01T06:59:59.1Z
9999-12-31T23:59:59Z 9999-12-31T23:59:59Z
2400-03-01T00:00:00+12:45 2400-02-29T11:15:00Z
TIMES
run log-filter 0 '' --utc < log
cmp normalized out
first='2026-10-25T02:30:00+02:00 first'
second='2026-10-25T02:30:00+01:00 second'
printf '%s\n' "$second" "$first" | run log-filter 0 '' --since 2026-10-25T00:30:00Z --before 2026-10-25T01:30:00Z
printf '%s\n' "$first" | cmp - out
run log-filter 2 '--since must precede --before' --since 2000-02-29T23:59:59.1-07:00 --before 0000-02-29T00:00:00Z </dev/null
[[ ! -s out ]]
date_error='expected a Gregorian date in YYYY-MM-DD form'
run log-filter 2 "--since: $date_error" --since 2000-02-30T00:00:00Z --before bad <<< "$first"
[[ ! -s out ]]
run log-filter 2 '--before: expected Z or a signed HH:MM offset' --before 2000-02-29T00:00:00 <<< "$first"
[[ ! -s out ]]
printf '%s\n%s' "$first" '2000-02-2🚀T00:00:00Z' | run log-filter 1 "line 2: $date_error"
printf '%s\n' "$first" | cmp - out
[[ ! -e bin/calls ]]
