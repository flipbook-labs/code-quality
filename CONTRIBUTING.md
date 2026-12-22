# Contributing

Install the toolchain with [Rokit](https://github.com/rojo-rbx/rokit), fetch the Lute typedefs, and install package dependencies:

```sh
rokit install
lute setup
lute pkg install --vendor
```

The repository is a Lute package workspace. The root `pkg.luau` has no name or version, which makes it a virtual package, and lists each package under `workspace/` as a member. The CodeQuality package is the `workspace/code-quality` member, and the paths below are relative to that folder. The Lute scripts in `.lute/` stay at the root and work across every member.

Run the checks:

```sh
lute run lint
lute run analyze
lute test
```

`lute run lint` checks formatting with StyLua and runs these rules over the package's own source. `lute run analyze` type-checks the source with luau-lsp in strict mode.

Every pull request adds a change entry in `.changes/`, which [Changewrite](https://github.com/flipbook-labs/changewrite) turns into the changelog and the next version. [`.changes/README.md`](.changes/README.md) explains the format.

Each rule lives in its own folder under `src/rules/lints/<ruleName>` or `src/rules/style/<ruleName>`, with the rule in `init.luau` and its spec beside it as `<ruleName>.spec.luau`. When `lute lint --rules` walks a folder and finds `init.luau`, it loads only `init.luau` and skips sibling files, so specs can live right next to their rules without breaking lint runs. `pkg.luau` also excludes `!**/*.spec.luau` so consumers do not vendor spec files. Import internal modules through `@root` (defined in `src/.config.luau`, which ships with the package) rather than repo-root aliases like `@repo`, which do not resolve when vendored. Shared helpers go in `src/lib`.

## Adding a rule

1. Add `src/rules/lints/<ruleName>/init.luau` for a lint that catches likely bugs, or `src/rules/style/<ruleName>/init.luau` for house style. It returns a frozen `types.LintRule` from `src/types.luau`: a `name` in snake case and a `lint` function that takes the parsed file and returns its violations. Find nodes with `@std/syntax/query` and match them with the `is*` helpers in `@std/syntax/utils`, as the existing rules do. Write against the typedefs for the pinned Lute version in `~/.lute/typedefs`.
2. Add `<ruleName>.spec.luau` beside `init.luau`. Run snippets through `src/lib/lintSource.luau` and assert on the violations. Cover the code the rule flags and the nearby code it leaves alone.
3. If the rule reports inside a table type, report at `getReportLocation`'s location instead, and add a case to `src/lib/getReportLocation.lute.spec.luau`. Its comment explains why.
4. Add a row to its folder's table in the README, and a change entry in `.changes/`.

## Adding a code mod

A code mod follows the same pattern in `src/mods`. It returns a frozen table with a `transform` function, which takes the file's parse result and returns replacements for the nodes it rewrites. Its spec runs snippets through `src/lib/transformSource.luau` and compares the rewritten source. A mod can also declare `options`, which `lute transform` reads from the arguments after `--`, and an `initialize` function that runs once before the first file. `transformSource` takes the options and the file's path as extra arguments and runs `initialize` the same way. When a mod fixes what a rule flags, share the matching code through `src/lib`, as `stringMethodCall` does with `getStringMethodName`.
