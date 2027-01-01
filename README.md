# dX applications

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://dialect-x.com/brand/head-dark.svg">
  <img align="right" width="80" src="https://dialect-x.com/brand/head-light.svg" alt="dialect-X lynx">
</picture>

Run these programs from the repository root with [dX v0.36.0](https://github.com/dialect-x/dx/releases/tag/v0.36.0) or later and Wasmtime 48 on your `PATH`.
The [installation guide](https://github.com/dialect-x/dx/blob/main/docs/guide/installation.md) covers Linux and Apple Silicon macOS.
The sources, [seven libraries](pins/lib.dx) and [WASI interfaces](wit/wasi) work offline without a compiler checkout.

```sh
printf '%s\n' '{"ship":"Merlin"}' | dx run app/json-field.dx ship
dx run app/batch-plan.dx --limit 2 --budget 30 10 100 100 1
(cd app/replay && dx run --workspace ../.. --target replay --ticks 256)
```

The first command prints `"Merlin"`.
The planner stops two jobs at the deadline and leaves one queued.
The replay prints `(replay (ticks "256") (checksum "1696810863"))`.

## Choose a starting point

| Try | Start here | What to change |
| --- | --- | --- |
| Transform files | [Patch a directory](app/README.md#patch-several-json-files) | Preview changes before writing files. |
| Plan a batch | [Supervisor](app/README.md#supervise-asynchronous-jobs) | Change the launch rate, deadline and retry policy. |
| Inspect a project | [Outline](app/README.md#outline) | List declarations or [inspect an unsaved edit](app/README.md#outline-as-a-service). |
| Draw a chart | [Candles](app/README.md#inspect-a-synthetic-price-chart) | Change source observations and render frames. |
| Compare WASI versions | [Line counter](app/README.md#count-lines-through-wasi) | Count bytes from streams or files through either command interface. |
| Exchange HTTP messages | [Echo](app/README.md#serve-http-through-wasi) and [Fetch](app/README.md#fetch-a-url-through-wasi) | Send a request to a local server. |

The [application guide](app/README.md) includes build commands, input formats and expected results.
Build components with [wasm-tools](https://github.com/bytecodealliance/wasm-tools).
Use [native build tools](https://github.com/dialect-x/dx/blob/main/docs/guide/scripts.md#native-build-tools) for file grants when running dX source directly.
The [compiler](https://github.com/dialect-x/dx) maintains its built-in commands, test fixtures and the offline templates listed by `dx example --list`.

## Check a change

Use [dX v0.47.0](https://github.com/dialect-x/dx/releases/tag/v0.47.0) for the complete checks.
That version of the WIT generator discards unused callback arguments and empty result payloads with `_`.
Earlier generators report a difference when comparing the checked-in adapters.

```sh
dx fmt --check .
dx lint --workspace . --rule all --deny-warnings app
dx test
dx test --workspace . app/outline/api.dx
dx test --workspace . app/chart/sample.dx app/chart/plot.dx app/chart/view.dx
bash tests/project.sh
```

The lint step includes the [supervisor's clock units](app/README.md#supervise-asynchronous-jobs).
Use `bash tests/batch-plan.sh` to check that milliseconds passed to a nanosecond timer produce a warning.

Run a host check independently with `bash tests/line-count.sh` or `bash tests/json-directory.sh`.
The [full check](tests/check.sh) runs with `bash tests/check.sh` and also needs Python 3 for independent comparisons and Node.js 26 for the [supervisor host](app/supervise.mjs).
The HTTP checks use loopback.
Use `dx select '(inside (file "lib.dx") (form target))' app` to find named targets.

## Check affected applications

Use the registry commands from the repository root to include the application libraries and their dependencies.

```sh
dx deps --registry --affected vendor/frame .
dx deps --registry --affected vendor/frame --print0 . |
  dx test --workspace . --files0-from -
```

The report names Chart and Frame.
The pipeline runs Frame’s ten discovered tests.
Check the seven drawing tests separately with the source files listed above.
Use `dx deps --registry --pin-group app/chart .` to find every library connected through a local path.

For the [Outline service](app/README.md#outline-as-a-service), check which tests depend on the declaration reader with dX v0.42.0 or later.

```sh
dx test --workspace . --list --affected vendor/documentation/declaration.dx app/outline/api.dx
```

Omit `--list` to run the six tests.

## Check the sources

The [application history](https://github.com/dialect-x/dx/tree/a8026ea1ccfc83dcd9abdd59cd4dfbeba3c34ba31b241d9154f15fa6f8fbdc34/app) starts with the programs extracted from the compiler repository.
See the [CC0 dedication](LICENSE).

[Outline](app/README.md#outline-as-a-service) uses the runtime files of the two protocol libraries.
Their tests need a workspace that includes both packages.
The following Bash commands use Git to check those tests in the unpacked tree and compare all seven libraries with their locked sources.
These checks write only to a new temporary directory.

```sh
(
  set -eu
  work=$(mktemp -d)
  trap 'rm -r -- "$work"' EXIT
  cp -R pins "$work/"
  dx fetch --locked "$work/pins"
  mkdir "$work/verified"
  for name in documentation frame physics stream technical-analysis; do
    dx fetch --locked --unpack "$name" "$work/verified/$name" "$work/pins"
  done
  dx fetch --locked --unpack-tree protocol "$work/tree" "$work/pins"
  protocol="$work/tree/incubator/protocol"
  (cd "$protocol" && dx test --workspace . mcp service)
  for name in mcp service; do
    mkdir "$work/verified/$name"
    for file in "$protocol/$name/"*.dx; do
      case "$file" in *.test.dx) continue ;; esac
      cp "$file" "$work/verified/$name/"
    done
  done
  diff -r vendor "$work/verified"
)
```

## Use Frame from a Git pin

The [chart](app/chart/lib.dx) draws with [Frame](https://github.com/dialect-x/pkg/tree/main/stable/graphics/frame).
To transfer this one dependency to another machine, start from a clean checkout and create a separate lock with just Frame.
Keep the [technical indicators](vendor/technical-analysis) in the project.
Run these commands in Bash at the repository root.

```bash
work=$(mktemp -d)
(cd app/chart && dx build --workspace ../.. --target chart -o "$work/reference.wasm")
mkdir "$work/source" "$work/pins"
git archive HEAD app/chart vendor/technical-analysis | tar -x -C "$work/source"
cat > "$work/pins/lib.dx" <<'DX'
; Selects one drawing library and its scene interface.
(library "drawing"
  (depend frame (git "https://github.com/dialect-x/pkg.git"
    "57bf60e225bab48711a9aa111cdb39fc003da0302051229637082ebe172d7570"
    "stable/graphics/frame")))
DX
dx fetch "$work/pins"
dx fetch --locked --export "$work/transfer" "$work/pins"
```

On the receiver, start with the application and both lock inputs in `source`.
The remaining commands work offline without Git or Node.

```bash
cd "$work/source"
mkdir pins
cp "$work/pins/lib.dx" "$work/pins/dx.lock" pins/
dx fetch --locked --from "$work/transfer" pins
dx fetch --locked --unpack frame vendor/frame pins
dx test --workspace . vendor/frame app/chart/sample.dx app/chart/plot.dx app/chart/view.dx
(cd app/chart && dx build --workspace ../.. --target chart -o "$work/copy.wasm")
cmp "$work/reference.wasm" "$work/copy.wasm"
```

All 17 tests pass and `cmp` prints nothing.
The [scene contract](vendor/frame/wit/lib.wit) travels with the drawing code.
