#!/usr/bin/env bash
set -euo pipefail
repo=$(cd -- "$(dirname -- "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"

reindent="$repo/app/reindent.dx"
printf '\r\n\t  λ\r\t \t🙂\n \t\n\t end' | dx run "$reindent" --prefix '> ' > out
printf '\r\n>  λ\r> \t🙂\n \t\n> end' | cmp - out
printf '  a\n    b\n' | dx run "$reindent" > out
printf 'a\n  b\n' | cmp - out
status=0
printf 'valid\n\377' | dx run "$reindent" > out 2> err || status=$?
[[ $status == 1 && ! -s out ]]
grep -Fxq 'reindent: invalid UTF-8 at byte 6' err

check_format_modes() {
  local status=0
  "$@" --help > help
  "$@" --write --check --help | cmp - help
  "$@" --check --write --progress missing > out 2> err || status=$?
  [[ $status == 2 && ! -s out ]] || exit 1
  printf "%s\n" 'format-json: --check and --write cannot be combined' "Try 'format-json --help' for usage." | cmp - err
}
format_script="$repo/app/format-json.dx"
check_format_modes dx run "$format_script"
dx build "$format_script" -o format-json.wasm
check_format_modes wasmtime run format-json.wasm


check_json_field() {
  local status=0
  "$@" -h > out
  "$@" --help | cmp - out
  grep -Fq 'Object key to select.' out
  grep -Fq -- '--default <JSON>' out
  "$@" --default '[' --pointer '~' --help | cmp - out
  printf '{"-h":42}\n' | "$@" -- -h > out
  printf '42\n' | cmp - out
  "$@" </dev/null > out 2> err || status=$?
  [[ $status == 2 && ! -s out ]] || exit 1
  grep -Fq 'key' err
  "$@" k </dev/null > out
  [[ ! -s out ]] || exit 1
  # Split the first four-byte scalar between reads and leave the final record unterminated.
  printf '%4088s{"k":"🙂"}\r\n{"k":42}' '' > json-input
  "$@" k < json-input > out
  printf '"🙂"\n42\n' | cmp - out
  status=0
  printf '%s\r\n%s\n%s\n%s' '{"k":null}' '{}' '{"k":1,"\u006b":2}' '{"k": [true, 9007199254740993]}' |
    "$@" k > out
  printf 'null\n1\n[true,9007199254740993]\n' | cmp - out
  printf '{"k":false}\n{"🙂🍋":}\n{"k":true}' | "$@" k > out 2> err || status=$?
  [[ $status == 1 ]] || exit 1
  printf 'false\n' | cmp - out
  printf 'line 2, column 7: invalid JSON\n' | cmp - err
  printf '%s\n' '{"/a":1,"a":2}' | "$@" /a > out
  printf '1\n' | cmp - out
  printf '%s\n' '{"a/b":[{"~":null}]}' '{"a/b":[]}' '{"a/b":0}' '{}' '{"a/b":[{"~":9007199254740993}]}' |
    "$@" --pointer /a~1b/0/~0 > out
  printf 'null\n9007199254740993\n' | cmp - out
  printf '[]\r\nfalse\nnull' | "$@" --pointer '' > out
  printf '[]\nfalse\nnull\n' | cmp - out
  status=0
  "$@" --pointer '/🍋/~2' </dev/null > out 2> err || status=$?
  [[ $status == 2 && ! -s out ]] || exit 1
  printf "%s\n" 'json-field: invalid JSON Pointer at UTF-16 offset 4' "Try 'json-field --help' for usage." | cmp - err
  status=0
  printf 'not JSON\n' | "$@" --default '["🙂",]' k > out 2> err || status=$?
  [[ $status == 2 && ! -s out ]] || exit 1
  printf "%s\n" 'json-field: invalid --default JSON at UTF-16 offset 6' "Try 'json-field --help' for usage." | cmp - err
  printf '%s\n' '{}' '{"k":null}' '{"k":false}' '{"k":0}' '{"k":""}' |
    "$@" --default $'{\n "id": 9007199254740993\n}' k > out
  printf '%s\n' '{"id":9007199254740993}' null false 0 '""' | cmp - out
  printf '%s\n' '{"a":[null]}' '{"a":[]}' '{"a":true}' '{}' |
    "$@" --pointer /a/0 --default='"missing"' > out
  printf '%s\n' null '"missing"' '"missing"' '"missing"' | cmp - out
  status=0
  printf '{}\n{\n' | "$@" --default null k > out 2> err || status=$?
  [[ $status == 1 ]] || exit 1
  printf 'null\n' | cmp - out
  printf 'line 2, column 2: invalid JSON\n' | cmp - err
  local fallback
  for fallback in '' --default=null; do
    status=0
    printf '%s\n' '{"a":{"k":1}}' '{"a":{"k":2,"\u006b":3}}' '{"a":{"k":4}}' |
      "$@" --pointer /a/k ${fallback:+"$fallback"} > out 2> err || status=$?
    [[ $status == 1 ]] || exit 1
    printf '1\n' | cmp - out
    printf 'line 2: duplicate field at token 2\n' | cmp - err
    status=0
    printf '%s\n' '{"00":"ok"}' '[false]' | "$@" --pointer /00 ${fallback:+"$fallback"} > out 2> err || status=$?
    [[ $status == 1 ]] || exit 1
    printf '"ok"\n' | cmp - out
    printf 'line 2: invalid array index at token 1\n' | cmp - err
  done
}
json_script="$repo/app/json-field.dx"
check_json_field dx run "$json_script"
dx build "$json_script" -o json-field.wasm
check_json_field wasmtime run -W gc=y,function-references=y,tail-call=y json-field.wasm


# Every 4096-byte stdin read ends at a different point in a Base64 group.
python3 - <<'PY'
import base64

data = bytes(range(256)) * 64 + bytes(1)
with open("raw", "xb") as raw, open("encoded", "xb") as encoded:
    raw.write(data)
    encoded.write(base64.b64encode(data))
PY
check_base64() {
  local status=0
  "$@" -h > out
  grep -Fxq 'Usage: base64 [OPTIONS]' out
  grep -Fq -- '-d, --decode' out
  "$@" < raw > out
  cmp encoded out
  "$@" --decode < encoded > out
  cmp raw out
  "$@" -d --stream < encoded > out
  cmp raw out
  "$@" --stream < raw > out 2> err || status=$?
  [[ $status == 2 && ! -s out ]] || exit 1
  grep -Fxq 'base64: --stream requires --decode' err
  status=0
  printf 'Zm9vZh==' | "$@" -d > out 2> err || status=$?
  [[ $status == 1 && ! -s out ]] || exit 1
  printf 'nonzero Base64 padding bits at 5\n' | cmp - err
  status=0
  printf 'Zm9vZh==' | "$@" -d --stream > out 2> err || status=$?
  [[ $status == 1 ]] || exit 1
  printf 'foo' | cmp - out
  printf 'nonzero Base64 padding bits at 5\n' | cmp - err
  status=0
  printf 'Zm9vZg=' | "$@" -d --stream > out 2> err || status=$?
  [[ $status == 1 ]] || exit 1
  printf 'foo' | cmp - out
  printf 'incomplete Base64 at 7\n' | cmp - err
  status=0
  printf 'AA==\n' | "$@" -d > out 2> err || status=$?
  [[ $status == 1 && ! -s out ]] || exit 1
  printf 'invalid Base64 padding at 4\n' | cmp - err
}
base64_script="$repo/app/base64.dx"
check_base64 dx run "$base64_script"
dx build "$base64_script" -o base64.wasm
check_base64 wasmtime run -W gc=y,function-references=y,tail-call=y base64.wasm


check_latest() {
  local status=0
  "$@" --help > out
  grep -Fxq 'Usage: latest [OPTIONS]' out
  printf '1.0.0\r\n1.2.0+first\n1.2.0+second\n1.2.0-rc.2' | "$@" > out
  printf '1.2.0+first\n' | cmp - out
  printf '1.0.0+%05000d\n1.0.1-dev' 0 | "$@" > out
  printf '1.0.1-dev\n' | cmp - out
  printf '1.0.0\n1.0.1-rc.01\n3.0.0\n' | "$@" > out 2> err || status=$?
  [[ $status == 1 && ! -s out ]] || exit 1
  printf 'line 2: leading zero at offset 9\n' | cmp - err
  status=0
  "$@" </dev/null > out 2> err || status=$?
  [[ $status == 1 && ! -s out ]] || exit 1
  printf 'latest: expected at least one version\n' | cmp - err
  status=0
  printf '1.0.0\n\377' | "$@" > out 2> err || status=$?
  [[ $status == 1 && ! -s out ]] || exit 1
  printf 'invalid UTF-8 at byte 6\n' | cmp - err
}
latest_script="$repo/app/latest.dx"
check_latest dx run "$latest_script"
dx build "$latest_script" -o latest.wasm
check_latest wasmtime run -W gc=y,function-references=y,tail-call=y latest.wasm
