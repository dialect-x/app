# dX applications

Run a command, inspect a reusable component or play a game from source.
Start with [dX v0.36.0](https://github.com/dialect-x/dx/releases/tag/v0.36.0) and Wasmtime 48 on your `PATH`.
The [installation guide](https://github.com/dialect-x/dx/blob/main/docs/guide/installation.md) covers Linux and Apple Silicon macOS.
Run the examples from the root of this repository.

```sh
dx run app/hello.dx "Hello from the harbor"
printf 'id,name\n1,Ferry\n' | dx run app/csv-json.dx -o -
dx test --workspace . app/dusk
```

The programs use [five pinned libraries](pins/lib.dx) from the [package collection](https://github.com/dialect-x/pkg).
The [source copies](vendor) and [shared interfaces](wit) let you run the examples offline with the installed tools.

## Choose a starting point

| Try | Start here | What to change |
| --- | --- | --- |
| Play a game | [Dusk Ferry](app/dusk/play.md) | Steer by hand or replace a [pilot](app/dusk/pilot.dx) and replay the same trip in a browser and Wasmtime. |
| Transform files | [Patch a directory](app/README.md#patch-several-json-files) | Check every change before committing the output. |
| Coordinate local workers | [Change feed](app/README.md#relay-file-changes-to-local-workers) | Acknowledge a delivery or retry it after a failure. |
| Compare two implementations | [Delivery prices](app/shipping/lib.dx) | Call dX, C or WebAssembly through a [shared interface](app/shipping/wit/lib.wit). |
| Inspect a project | [Outline](app/README.md#outline) | List the public declarations in a module. |
| Build a WASI command | [Line counter](app/README.md#count-lines-through-wasi) | Select a WASI version and run it on files or standard input. |
| Draw a chart | [Candle chart](app/README.md#inspect-a-synthetic-price-chart) | Change the source observations and inspect the rendered frames. |

The [application guide](app/README.md) includes build commands, input formats and expected results.
Component builds also need [wasm-tools](https://github.com/bytecodealliance/wasm-tools).
Use the [native build tools](https://github.com/dialect-x/dx/blob/main/docs/guide/scripts.md#native-build-tools) for file grants or network services.

## Check a change

```sh
dx fmt --check .
dx test --workspace . app vendor
dx test --workspace . app/chart/sample.dx app/chart/plot.dx app/chart/view.dx app/dusk/harbor.dx app/dusk/waterfront.dx
dx deps --workspace . --wit --target glide --check-contract --adapters app/dusk
```

Use `dx select '(inside (file "lib.dx") (form target))' app` to find build targets.
Run a named target from its directory and give it the repository root as its workspace.

```sh
(cd app/replay && dx run --workspace ../.. --target replay --ticks 256)
```

The simulation prints `(replay (ticks "256") (checksum "1696810863"))`.

## Check the sources

Edit application code here.
The [compiler](https://github.com/dialect-x/dx) uses a pinned selection for integration tests and installed examples.
The [application history](https://github.com/dialect-x/dx/tree/a8026ea1ccfc83dcd9abdd59cd4dfbeba3c34ba31b241d9154f15fa6f8fbdc34/app) starts with the programs extracted from the compiler repository.
The browser assets in [host/gpu](host/gpu) come from [the same revision](https://github.com/dialect-x/dx/tree/a8026ea1ccfc83dcd9abdd59cd4dfbeba3c34ba31b241d9154f15fa6f8fbdc34/host/gpu).
See the [CC0 dedication](LICENSE).

To compare the five libraries with their published Git sources, run this block in Bash with Git available.
It only writes to a new temporary directory.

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
  diff -r vendor "$work/verified"
)
```
