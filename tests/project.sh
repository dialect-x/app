#!/usr/bin/env bash
# Exercises the standalone commands and renders a frame through the published interface.
set -euCo pipefail
cd -- "$(dirname -- "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

# Build every loose entry, including modules imported by another application.
for source in app/*.dx; do
  case $source in
    *.test.dx) continue ;;
    app/supervise.dx|app/compression.dx) flags=(--module) ;;
    *) flags=() ;;
  esac
  name=${source##*/}
  dx build ${flags[@]+"${flags[@]}"} "$source" -o "$work/${name%.dx}.wasm"
done

printf '%s\n' '(fn hidden [] i32/T 0)' '(export/fn size [] i32/T 1)' |
  (cd app/outline && dx run --workspace ../.. --target outline) |
  cmp - <(printf '2\tsize\n')

replay() {
  (cd app/replay && dx run --workspace ../.. --target replay --ticks "$1") |
    cmp - <(printf '(replay (ticks "%s") (checksum "%s"))\n' "$1" "$2")
}
replay 0 -1575238379
replay 256 1696810863
replay 256 1696810863

dx test --workspace . app/chart/sample.dx app/chart/plot.dx app/chart/view.dx
(cd app/chart && dx build --workspace ../.. --target chart -o "$work/chart.wasm")
wasm-tools validate "$work/chart.wasm"
wasmtime run -W gc=y,function-references=y,tail-call=y --invoke 'render(1, 1, 0)' "$work/chart.wasm" |
  cmp - <(printf '%s\n' '[{x: 0, y: 0, width: 1, height: 1, rgba: 4280292365}]')
