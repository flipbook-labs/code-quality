-- Package-local aliases for CodeQuality's own modules. This file ships with
-- the package (see `files` in `pkg.luau`) so `@root` still resolves inside a
-- vendored copy even when the consuming repo defines its own `@root`.
return {
	luau = {
		aliases = {
			root = "./",
		},
	},
}
