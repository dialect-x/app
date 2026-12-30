# Working on dX applications

Read `.local/README.md` first if present.
See the [application index](README.md) for the supported tools and checks.
Use the installed `dx` from `PATH`.
Keep examples runnable from a checkout with no compiler source tree or sibling registry.

## Source layout

Put loose commands in `app/` and share their helpers in `app/shared/`.
Use a named directory with `lib.dx` for each library or collection of build targets.
Keep dependent libraries beside one another because registry discovery stops at each manifest.
Check `dx deps --registry --affected DIRECTORY .` before integrating a manifest change.
Put package interfaces in a sibling `wit/` and keep shared, versioned WIT packages under the workspace root.
Use the installed tools for compiler examples and browser hosts.
Keep standalone programs and their behavior checks in this repository.
Use the standard library or explicit dependencies from the [registry](https://github.com/dialect-x/pkg).
Update the [pins](pins/lib.dx), [lock](pins/dx.lock) and corresponding [vendor files](vendor) together when a dependency changes.
Check the copies against their published sources using the [verification procedure](README.md#check-the-sources).

Use lowercase filenames with hyphens and singular module names.
Use two spaces per indentation level in dX.
Keep declarations private unless a caller uses them.
Document each exported form with a single `;` and a direct third-person summary.
Keep the dX and Wasm interfaces separate and check the WIT contract when an entry point changes.
Write one sentence per line in prose and omit the serial comma.

## Verification

Use `dx test --workspace . app/NAME` or a single test file for the first check.
Run the affected command or component through its documented entry point.
Verify failure cases alongside normal output.
Keep plain `dx test` working from the root.
Use `--workspace .` when a program imports a sibling library.
Run [the application checks](README.md#check-a-change) with `bash tests/check.sh` before integration.
Keep generated artifacts and temporary files outside tracked sources.
Update the application guide alongside behavior changes.

Use a normal fast-forward push after fetching and reviewing the destination.
Check corresponding compiler consumers when proposing a new application pin.
