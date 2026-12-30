#!/usr/bin/env bash
set -euo pipefail
repo=$(cd -- "$(dirname -- "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"

mkdir -p 'grant dir/empty' 'grant dir/many' outside
touch 'grant dir/λ🙂' 'grant dir/.hidden' 'outside/secret'
ln -s empty 'grant dir/link'
ln -s ../outside 'grant dir/escape'
printf '%s\n' .hidden empty/ escape@ link@ many/ λ🙂 > expected
# Keep the complete records larger than one 65,520-byte directory page.
printf -v suffix '%0128d' 0
# Bash 3.2 drops the leading zeros in a brace range.
for ((i=1; i<=420; i++)); do
  printf -v name '%03d-%s-λ🙂' "$i" "$suffix"
  : >"grant dir/many/$name"
  printf '%s\n' "$name"
done > many

check_directory() {
  local status=0
  "$@" --help > out
  grep -Fxq '      Relative directory. (default: .)' out
  "$@" --dx-complete --h > out
  printf '%s\0' --help | cmp - out
  "$@" --dx-complete . > out
  [[ ! -s out ]] || exit 1
  "$@" empty extra > out 2> err || status=$?
  [[ $status == 2 && ! -s out ]] || exit 1
  grep -Fxq "list-directory: unexpected argument 'extra'" err
  "$@" > out
  cmp expected out
  "$@" empty > out
  [[ ! -s out ]] || exit 1
  "$@" many > out
  cmp many out
  for path in missing λ🙂 link escape ../outside "$work/outside"; do
    if "$@" "$path" > out 2> err; then exit 1; fi
    [[ ! -s out ]] || exit 1
    grep -Fxq "Cannot list directory: $path" err
  done
}

# Checks WASI 0.3 names, grants and argument diagnostics.
(
  cd "$repo/app/list-directory-p3"
  dx deps --workspace "$repo" --wit --target command --check-adapters main
  dx build --workspace "$repo" --target command -o "$work/list-p3.wasm"
)
p3=(wasmtime run -W gc=y,tail-call=y,function-references=y -S p3)
if command -v timeout >/dev/null; then p3=(timeout 30 "${p3[@]}"); fi
check_directory "${p3[@]}" --dir 'grant dir::.' list-p3.wasm
"${p3[@]}" --dir outside::/other --dir 'grant dir::.' list-p3.wasm > out
cmp expected out
if "${p3[@]}" list-p3.wasm > out 2> err; then exit 1; fi
[[ ! -s out ]] || exit 1
grep -Fxq 'Cannot list directory: .' err


summary="$repo/app/file-summary.dx"
dx test "$summary"
dx build "$summary" -o summary.wasm
mkdir -p report/sub report/empty
touch report/.env report/.settings.json report/sub/archive.tar.gz report/sub/🙂.json 'report/with.a,b'
ln -s sub report/link
wasmtime run --dir report::. summary.wasm > summary.csv
printf '%s\n' extension,count ,1 '"a,b",1' gz,1 json,2 | cmp - summary.csv
wasmtime run --dir report::. summary.wasm empty > summary.csv
printf '%s\n' extension,count | cmp - summary.csv
if wasmtime run summary.wasm > summary.csv 2> summary.err; then exit 1; fi
[[ ! -s summary.csv ]] || exit 1
grep -Fxq 'Cannot list directory: .' summary.err
