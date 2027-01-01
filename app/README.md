# Applications

Start at the root of [the application repository](../README.md) with the installed `dx` on your path.
The commands under `app/` use the bundled libraries and [WASI interfaces](../wit/wasi) offline.
Use `dx example --list` to find the separate templates supplied by dX.

## Count lines through WASI

The [line counter](line-count/main.dx) is a standalone WASI component that needs no dX host.
It reads standard input or the files named by its arguments and reports each unreadable path before failing.

```sh
(
  set -eu
  work=$(mktemp -d)
  trap 'rm -r -- "$work"' EXIT
  (cd app/line-count && dx build --workspace ../.. --target command -o "$work/line-count.wasm")
  printf 'one\ntwo\n' > "$work/words"
  wasmtime run -W gc=y,tail-call=y,function-references=y --dir "$work::." "$work/line-count.wasm" words
)
```

The command prints `2 words`.
Each `--dir` option grants one directory and other paths are rejected before any file is opened.

The [WASI 0.3 command](line-count-p3/main.dx) uses the same arguments and produces the same counts.
With Wasmtime 48, change the build directory to `app/line-count-p3` and add `-S p3` after `wasmtime run`.

## List a directory through WASI

The [WASI 0.3 directory command](list-directory-p3/main.dx) reads batches of entries and sorts them by name.
The command marks directories with `/` and symbolic links with `@`.
Grant a directory as `.` and optionally supply a relative path below it.

```sh
(
  set -eu
  work=$(mktemp -d)
  trap 'rm -r -- "$work"' EXIT
  (cd app/list-directory-p3 && dx build --workspace ../.. --target command -o "$work/list.wasm")
  wasmtime run -W gc=y,tail-call=y,function-references=y -S p3 --dir 'app::.' "$work/list.wasm" line-count
)
```

## Serve HTTP through WASI

The [echo service](web-echo/main.dx) implements the WASI `incoming-handler` interface.
It greets `GET /` and streams the body of `POST /echo` back with its content type.

```sh
(
  set -eu
  work=$(mktemp -d)
  trap 'rm -r -- "$work"' EXIT
  (cd app/web-echo && dx build --workspace ../.. --target service -o "$work/web-echo.wasm")
  wasmtime serve -W gc=y,tail-call=y,function-references=y --addr 127.0.0.1:8080 "$work/web-echo.wasm"
)
```

The [WASI 0.3 service](web-echo-p3/main.dx) serves the same routes and forwards request trailers.
To run it with Wasmtime 48, change the build directory to `app/web-echo-p3` and add `-S p3` after `wasmtime serve`.

Send it a request from another terminal.

```sh
curl --data-binary 'hello' http://127.0.0.1:8080/echo
```

If the request body ends early, the response is cut off instead of ending normally, so clients can detect the failure.

## Fetch a URL through WASI

The [WASI 0.3 client](web-fetch-p3/main.dx) uses the same arguments as the WASI 0.2 command below.
To run it, build in `app/web-fetch-p3` and use `-S p3,http=y`.

The [fetch command](web-fetch/main.dx) sends a `GET` request through the WASI HTTP client and writes the response body to standard output.

```sh
(
  set -eu
  work=$(mktemp -d)
  trap 'rm -r -- "$work"' EXIT
  (cd app/web-fetch && dx build --workspace ../.. --target command -o "$work/web-fetch.wasm")
  wasmtime run -W gc=y,tail-call=y,function-references=y -S http=y "$work/web-fetch.wasm" http://127.0.0.1:8080/
)
```

This example reads from the [echo service](#serve-http-through-wasi) while it is running.
The `-S http=y` option grants access to the network.
A failed request, an incomplete body or a status of 400 or higher prints a message to standard error and exits with status 1.
The command does not follow redirects.

## Inspect a synthetic price chart

The [chart](chart/scene.dx) uses the [scene interface](../vendor/frame/wit/lib.wit) from Frame.
It combines 233 [synthetic one-minute observations](chart/sample.dx) into five-minute candles.
The time grid spans 09:30 through 13:30 UTC, excluding the end time.
Drag the slider to inspect one interval while keeping the full session visible.

To inspect a frame with dX v0.36.0 and Wasmtime, run these commands from the repository root.

```sh
(
  set -euC
  work=$(mktemp -d)
  trap 'rm -r -- "$work"' EXIT
  (cd app/chart && dx build --workspace ../.. --target chart -o "$work/chart.wasm")
  wasmtime run -W gc=y,function-references=y,tail-call=y --invoke 'render(1, 1, 0)' "$work/chart.wasm"
)
```

The one-pixel frame has a single fill with RGBA value `4280292365`.
For the interactive version, use dX v0.37.0 or a compiler with `frame` in `dx example --list` and choose a new path for the offline page.

```sh
(
  set -euC
  work=$(mktemp -d)
  trap 'rm -r -- "$work"' EXIT
  dx build --workspace . --module app/chart/scene.dx -o "$work/chart.wasm"
  dx example frame "$work/player"
  gpu=$work/player/host/gpu
  dx build "$gpu/web/page.dx" -o "$work/page.wasm"
  (cd "$gpu" && wasmtime run --dir . -W gc=y,function-references=y,tail-call=y,exceptions=y \
    "$work/page.wasm" --ticks 48 --rate 3 < "$work/chart.wasm") > chart.html
)
```

The large number is the selected close in currency units.
The second row shows the open, high, low, volume, five-bucket simple moving average and seven-change relative strength index.
The [indicators](https://github.com/dialect-x/pkg/blob/1b355beef9e670dfdec206e2613199f59b961fef37a57924f7d0c952ed1b1e86/stable/finance/technical-analysis/README.md#indicators-aligned-to-buckets) restart after missing or incomplete intervals.
A double dash marks an unavailable value.

Tick 17 selects the missing 10:55 interval.
Tick 47 selects the amber candle with only three observed minutes.
The slider measures playback time and the chart header shows the selected interval's start time.

The [component check](../tests/project.sh) also verifies the single-pixel result through Wasmtime.
Run `dx test --workspace . app/chart/sample.dx app/chart/plot.dx app/chart/view.dx` for the dX checks.

## Plan a batch before launching jobs

Use [batch-plan](batch-plan.dx) to check a proposed concurrency limit against a shared time budget.
Supply the budget and each job duration as whole milliseconds.
The planner advances a simulated clock and never launches the jobs.

```sh
dx run app/batch-plan.dx --limit 2 --budget 30 10 100 100 1
```

```text
finished 0 10
stopped 0 30
stopped 10 30
queued
```

Each row corresponds to one input in order.
A started job shows its start and end times relative to the beginning of the batch.
The first job frees its worker at 10 ms, so the third job starts then.
At 30 ms the supervisor stops both active jobs and leaves the fourth queued.
A job due exactly at the deadline also stops.
The model assumes immediate cleanup and no scheduling overhead.

Use `--spacing` to require a minimum interval between consecutive launches.
The first job can start immediately.
Each admitted job holds a worker slot even while it waits for a launch token.

```sh
dx run app/batch-plan.dx -l 2 -b 10 --spacing 5 8 1 4 2 0
```

```text
finished 0 8
finished 5 6
waiting
waiting
queued
```

The third and fourth jobs hold slots when the next token falls due at the deadline.
They remain `waiting` and the last job stays `queued` because it never acquired a slot.

## Supervise asynchronous jobs

Use the [dX supervisor](supervise.dx) to admit jobs, pace launches and wait for cleanup.
Run `dx test app/supervise.test.dx app/supervise.dx` for [deterministic schedules](supervise.test.dx) without a host timer.
Pass elapsed nanoseconds from the same monotonic clock to every operation.

- `admit` returns `Claimed` with a zero-based input index and a job, or `Unavailable` with any stop requests.
- `permit` charges an attempt against the shared token bucket.
  Launch on `Launch`, check again after the duration in `Wait` and deliver any stops in `AwaitStop` before waiting for cancellation or the deadline.
- `finish` acknowledges cleanup and returns any new stops for other jobs.
  Match stop handles by identity because the next job can reuse the same worker slot.
- `outcome` remains `Pending` until every admitted job has finished.
  A `Failed` result carries the same zero-based index returned by `admit`.

### Check the clock units

The supervisor accepts budgets, pacing periods and retry settings in milliseconds.
It measures elapsed time and retry delays in nanoseconds.
A ten-millisecond deadline expires at 10,000,000 nanoseconds.
Both `duration/milliseconds` and `duration/nanoseconds` return `i64/T`, so either call type-checks.

Try this caller from the repository root without saving a file.

```sh
dx lint --workspace . --rule unit --deny-warnings --stdin-file app/budget-left.dx <<'DX'
(import supervise :as batch)
(import std/duration)

(fn budget-left [(session batch/Session) (elapsed duration/T)] i64/T
  (batch/remaining session (duration/milliseconds elapsed)))
DX
```

The warning identifies a result in `ms` reaching a parameter that expects `ns`.
With `--deny-warnings` the command exits with status 3.
Change `milliseconds` to `nanoseconds` and the command checks one comparison and exits successfully.
The [batch checks](../tests/batch-plan.sh) exercise both calls with the installed CLI.

### Run the Node adapter

To use the [Node adapter](supervise.mjs), build the supervisor as a Wasm module.
The example queues three delays of 10, 100 and 100 milliseconds with a concurrency limit of two.
All three share a 30 millisecond budget.

```sh
(
  work=$(mktemp -d) || exit 1
  trap 'rm -rf -- "$work"' EXIT
  dx build --module app/supervise.dx -o "$work/supervise.wasm" &&
    node app/supervise.mjs "$work/supervise.wasm"
)
```

Expect `Timed out and waited for cleanup`.
The host keeps one deadline timer for the batch and passes monotonic elapsed nanoseconds to Wasm.
The [task group](https://github.com/dialect-x/dx/blob/a8026ea1ccfc83dcd9abdd59cd4dfbeba3c34ba31b241d9154f15fa6f8fbdc34/.claude/skills/dx/references/standard-library/tasks.md#task-group-deadlines) checks the deadline on wakeup, before each launch and before accepting a completion.
The adapter arms its timer before asking dX for the first input.
If timer setup consumes the budget, no job starts.
An early wakeup schedules another timer for the remaining duration rounded up to milliseconds.
A completion at the deadline counts as a timeout even if the timer callback is late.

Import `supervise` from `app/supervise.mjs` to supply your own nonempty array of jobs.
Pass the instantiated module's exports, the jobs and a positive integer timeout in milliseconds up to 2147483647.
The optional fourth argument accepts a concurrency `limit` and a caller `signal`.

```js
const controller = new AbortController()
const results = await supervise(instance.exports, jobs, 5000, {
  limit: 4,
  signal: controller.signal,
})
```

The limit must be a positive signed 32-bit integer and defaults to the batch length.
dX tracks waiting inputs by index and assigns each admitted job a fresh handle.
The adapter starts jobs in input order and reuses free slots as jobs settle.
Only live jobs need abort controllers.
The host still holds the input functions and the ordered result array for the entire batch.

Each job receives an `AbortSignal` and returns a value or a promise.
On success the adapter returns results in input order.
A terminal failure, deadline or caller cancellation stops admission and signals all remaining workers.
After every started job settles, the adapter rejects with the first failure, a `TimeoutError` or the caller’s cancellation reason.
An already aborted signal or cancellation during setup prevents any launch.
A shared signal still cancels the batch if an earlier listener calls `stopImmediatePropagation()`.
A worker that ignores cancellation can delay cleanup indefinitely.
Synchronous code can block the event loop until it returns.

Worker handles remain opaque WasmGC references throughout the exchange.
The native `claim` result contains the zero-based index, opaque job and stop requests from one deadline check.
When no input is admitted, the index is `-1` and the job is `null`.
The adapter passes a fresh clock reading to `charge` before each paced attempt or retry.
The result carries the delay and any stops due at that instant.
The host maps worker handles to abort controllers and delivers each stop request once.
The module imports no host functions.
Run `node tests/supervise.mjs` to exercise the real timer and deterministic callback schedules.

### Pace launches and retries

Use `rate` to share one [token bucket](https://github.com/dialect-x/dx/blob/a8026ea1ccfc83dcd9abdd59cd4dfbeba3c34ba31b241d9154f15fa6f8fbdc34/.claude/skills/dx/references/standard-library/retries.md#token-bucket-rate-limits) across the batch.
This example permits four immediate launches and replenishes three tokens per second.

```js
const results = await supervise(instance.exports, jobs, 30000, {
  limit: 8,
  rate: {burst: 4, refill: 3, periodMs: 1000},
})
```

Each initial launch and each retry costs one token.
The concurrency limit counts admitted jobs, including jobs waiting for a token or a retry.
The rate limits how often those jobs may start an attempt.
Omit `rate` for unrestricted launches.

The three rate settings must be positive signed 32-bit integers and a full refill must fit a dX duration.
Ready attempts request tokens in arrival order.
Only the first waiter schedules a refill timer and it checks the bucket again on wakeup.
When the next token cannot arrive before the deadline, the existing batch timer handles expiry.
Cancellation or failure wakes the queue without launching any remaining attempts.

### Retry transient failures

By default a job runs once.
Enable [capped exponential retries](https://github.com/dialect-x/dx/blob/a8026ea1ccfc83dcd9abdd59cd4dfbeba3c34ba31b241d9154f15fa6f8fbdc34/.claude/skills/dx/references/standard-library/retries.md) only for operations that are safe to repeat.
This batch of reads retries a busy service up to three times after the initial call.

```js
const results = await supervise(instance.exports, reads, 5000, {
  limit: 4,
  retry: {
    attempts: 4,
    initialMs: 100,
    capMs: 250,
    retryable: error => error.code === 'BUSY',
  },
})
```

Each job has its own attempt count and keeps its worker slot while waiting.
The classifier receives the error, zero-based input index and worker signal.
Return a boolean or a promise of one.
The classifier must also settle during cancellation.
The batch deadline includes classification and all retry waits.

After classification dX checks the attempt limit and remaining budget.
The example waits 100, 200 and 250 milliseconds if each retry fits.
The adapter schedules one timer per waiting worker and rechecks the deadline when it wakes.
A zero delay yields to the event loop so even synchronous failures allow cancellation.
A stop request clears outstanding waits and prevents another launch.

If no retry fits before the deadline, the job fails with its last error.
If time has already expired when the worker reports back, the timeout wins.

## Patch several JSON files

Use [patch-directory](patch-directory.dx) to preview one [JSON Patch](https://github.com/dialect-x/dx/blob/a8026ea1ccfc83dcd9abdd59cd4dfbeba3c34ba31b241d9154f15fa6f8fbdc34/docs/guide/filters.md#edit-a-document-or-a-stream-of-records) across a trusted directory.
For example, switch the port only if every configuration belongs to the development environment.

```sh
(
  set -eu
  root=$(mktemp -d)
  trap 'rm -rf -- "$root"' EXIT
  printf '%s\n' '{"stage":"dev","port":80}' > "$root/api.json"
  printf '%s\n' '{"stage":"dev","port":443}' > "$root/web.json"
  patch='[
    {"op":"test","path":"/stage","value":"dev"},
    {"op":"replace","path":"/port","value":443}
  ]'
  dx run --read-dir "$root" app/patch-directory.dx "$patch"
  dx run --write-dir "$root" app/patch-directory.dx --write "$patch"
  dx run --read-dir "$root" app/patch-directory.dx --check "$patch"
)
```

The preview shows only `"api.json"` and its new contents.
The final check prints nothing and exits successfully.
If a change is still needed, `--check` lists the paths and exits with status 1.

A failed test, an invalid file or a patch that leaves no root document stops the entire batch before any preview or write.
The command reports all affected paths and zero-based operation indices where available.
Pass `--json` for structured diagnostics or `--progress` for scan and write counts.
Use `--max-depth N` to change the default limit of 256 nested arrays or objects.

If the result [compares equal](https://github.com/dialect-x/dx/blob/a8026ea1ccfc83dcd9abdd59cd4dfbeba3c34ba31b241d9154f15fa6f8fbdc34/.claude/skills/dx/references/standard-library/json.md#compare-json-values) to the original, the file keeps its exact bytes and inode.
This includes changes only to number spelling or object member order.
Changed documents use two-space indentation and a final newline.
The [formatter](#format-a-directory-of-json-files) describes the same file selection, memory use and replacement rules.
Write only in a trusted directory without concurrent writers.
A write failure leaves earlier successful replacements in place.

## Format a directory of JSON files

[format-json](format-json.dx) previews the quoted path and proposed contents of each changed file.
It follows the same [file selection rules](#validate-a-directory-of-server-configurations) as the directory checker.
It accepts any JSON document and changes only whitespace outside tokens.
Each formatted file ends in one LF.

```sh
dx run --read-dir ./configs app/format-json.dx
dx run --read-dir ./configs app/format-json.dx --check
dx run --write-dir ./configs app/format-json.dx --write
```

Use `--check` in CI to list changed paths without their contents and exit 1 if formatting is needed.
Combining `--check` and `--write` exits with status 2 before scanning the directory.
The command checks all selected files before printing a preview or starting replacements.
A listing, reading or JSON syntax error leaves every file untouched.
Check mode retains just the changed paths between files.
Preview and write modes keep the proposed outputs in memory until the scan completes.

Use `--write` only in a trusted directory without concurrent writers.
Unchanged files keep their inode.
Each changed file gets a new inode with default permissions through [staged replacement](https://github.com/dialect-x/dx/blob/a8026ea1ccfc83dcd9abdd59cd4dfbeba3c34ba31b241d9154f15fa6f8fbdc34/.claude/skills/dx/references/commands/streams.md).
A replacement failure stops the command and leaves earlier successful replacements in place.

## Validate a directory of server configurations

[check-directory](check-directory.dx) applies the [stdin checker](check-config.dx) to visible `.json` files under a read-only directory grant.
Each file should contain a nonempty `servers` array whose entries have a nonempty string `host` and an integer `port` from 1 through 65535.

```sh
dx run --read-dir ./configs app/check-directory.dx --json
```

Run the command from the repository root with the directory containing your configurations in place of `./configs`.
An optional positional path selects a subtree relative to the grant.
The checker visits siblings in name order and finishes each subtree before the next sibling.
It skips symlinks, dot-prefixed entries and directories named `node_modules` or `_build`.

The checker continues after a listing, reading or validation failure and exits with status 1 if any failed.
With `--json` it writes one JSON line per failing path to stderr.
Each line carries the file name, up to eight issues with typed paths and a truncation flag.
Without `--json` it prefixes each diagnostic with the quoted path.
Success is silent unless progress reporting is enabled.

## Directory diagnostics and progress

Both directory commands accept `--json` and `--progress` independently.
Diagnostics go to stderr so they never become part of a preview or a list of paths on stdout.
Use `--json` for one event per line.
A failure identifies the phase and file, with an array of issues and a truncation flag.

```sh
dx run --read-dir ./configs app/check-directory.dx --json --progress
```

For a single file with an empty server list this prints two events.

```jsonl
{"event":"failure","phase":"check","file":"server.json","issues":[{"path":["servers"],"reason":"expected at least one server"}],"truncated":false}
{"event":"progress","phase":"check","processed":1,"failed":1}
```

Progress counts appear every 100 operations and at the end of the phase, including an empty phase.
The checker uses `check` and the formatter uses `scan` followed by `write` only when replacements were requested and the scan succeeded.
Scan and check count selected files and failed directory listings.
Each failing path counts once regardless of its issue count.
Formatting differences alone do not count as errors, even when `--check` exits 1.
Write counts attempted replacements, including the first failure that stops the phase.

## Latest event per UUID

[latest-event](latest-event.dx) reads one JSON object per line and selects the latest instant for each UUID.
Each result contains the canonical `id`, the UTC timestamp `at` and the winning JSON value `data`.
Other envelope fields are ignored.
Equal instants keep the first record.

```sh
dx run app/latest-event.dx <<'JSON'
{"id":"01234567-89AB-4CDE-8012-3456789ABCDE","at":"2024-03-01T00:30:00+01:00","data":"old"}
{"id":"01234567-89ab-4cde-8012-3456789abcde","at":"2024-02-29T23:45:00Z","data":"new"}
JSON
```

```json
{"id":"01234567-89ab-4cde-8012-3456789abcde","at":"2024-02-29T23:45:00Z","data":"new"}
```

The command keeps one winning record per UUID and prints results in UUID order after reading all input.
Malformed input reports its line and stops the command before it prints any records.

## Reindent

Use [reindent](reindent.dx) to move a code sample into a Markdown quote.
The command reads all of stdin, removes the common margin and adds the optional prefix to nonblank lines.
It preserves line endings and leaves whitespace-only lines alone.

```sh
printf '    (fn answer [] i32/T\n      42)\n' | dx run app/reindent.dx --prefix '> '
```

```text
> (fn answer [] i32/T
>   42)
```

## Outline

The [outline command](outline/main.dx) lists the line number and name of each public declaration in a dX source file.
It imports the [documentation package](https://github.com/dialect-x/pkg/tree/main/stable/tooling/documentation) through its [manifest](outline/lib.dx).
Start at the application repository root.

```sh
dx deps --workspace . app/outline
(cd app/outline && dx check --workspace ../.. --target outline)
(cd app/outline && dx run --workspace ../.. --target outline < ../chart/plot.dx)
```

The compiler needs the shared workspace to follow the package dependency.
The running command only reads standard input.

## Outline as a service

Use the [Outline service](outline/api.dx) with [dX v0.43.0](https://github.com/dialect-x/dx/releases/tag/v0.43.0) or later.
Run from the repository root.
Pass source text directly to inspect an unsaved change without reading imports or running the program.

```sh
source='(fn hidden [] i32/T 0) (export/fn size [] i32/T 7)'
dx cli --workspace . app/outline/api.dx symbols --source "$source" --prefix s
# {"symbols":[{"name":"size","line":1}]}
dx cli --workspace . app/outline/api.dx describe --source "$source" --name size
# {"name":"size","line":1,"signature":"(fn size [] i32/T)","markdown":"","tail":""}
```

`symbols` lists public declarations in source order with one-based line numbers.
Omit `--prefix` to include every name.
`describe` requires one exact public name.
It returns the signature, leading Markdown and trailing comment without function bodies or opaque layouts.

For an MCP client, set its working directory to the repository root and run `dx mcp --workspace . app/outline/api.dx`.
The client can call `symbols` with `source` and an optional `prefix` or `describe` with `source` and `name`.
Both tools return a JSON object as structured content and as text.
Use the same method names and fields with `dx jsonrpc --workspace . app/outline/api.dx`.

To check the [MCP connection](https://github.com/dialect-x/dx/blob/v0.43.0/docs/guide/service.md) from a shell, initialize a session and call `symbols`.
The [JSON field command](json-field.dx) reads the structured result from the second reply.

```sh
printf '%s\n' \
  '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-11-25","clientInfo":{"name":"outline","version":"1"},"capabilities":{}}}' \
  '{"jsonrpc":"2.0","method":"notifications/initialized"}' \
  '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"symbols","arguments":{"source":"(export/fn cost [] i32/T 7)"}}}' |
  dx mcp --workspace . app/outline/api.dx |
  sed -n '2p' |
  dx run app/json-field.dx --pointer /result/structuredContent
# {"symbols":[{"name":"cost","line":1}]}
```

## Replay

The [replay command](replay/main.dx) advances 257 independent points in the [motion package](../vendor/physics/motion.dx) at 64 ticks per second.
Run from the application repository root.

```sh
(cd app/replay && dx run --workspace ../.. --target replay --ticks 256)
```

The command prints `(replay (ticks "256") (checksum "1696810863"))`.
Changing the tick count changes the state before the command hashes the bit patterns of all four fields in input order.
The last vector contains a single active lane.
The [tests](../vendor/physics/motion.test.dx) also cover two and three active lanes and compare each tick with scalar arithmetic.

This example models gravity and a bounce when a point crosses the floor.
Points pass through one another and the model has no rotation, friction or resting contacts.
