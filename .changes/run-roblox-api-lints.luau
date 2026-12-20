return {
	bump = "minor",
	category = "Features",
	kind = "rules",
	flags = { "breaking" },
	summary = "Run Roblox's engine API lint rules (`Roblox/roblox-api-lints`) from `CodeQuality.lint` and replace overlapping rules.",
	body = [[
`CodeQuality.lint` now runs `Roblox/roblox-api-lints`'s default `rules` alongside CodeQuality's own rules, while keeping Roblox's `optional_rules` off by default. `CodeQuality.ROBLOX_RULES_PATH` and `CodeQuality.ROBLOX_OPTIONAL_RULES_PATH` are exported, and `CodeQuality.lint`'s `rules` option now accepts a list of rule paths.

The overlapping CodeQuality rules (`deprecated`, `roblox_incorrect_color3_new_bounds`, `roblox_manual_fromscale_or_fromoffset`, and `roblox_suspicious_udim2_new`) have been removed in favor of Roblox's `deprecated_api`, `instance_new_parent_argument`, `color3_new_out_of_range`, `prefer_udim2_from_scale_or_offset`, and `suspicious_udim2_new`, and Roblox datatype entries covered by `unused_return_value` have been trimmed from `must_use`.

`restricted_security` stays at Roblox's `"game"` default; plugin repos can set `restricted_security = { options = { context = "plugin" } }` under `lute.lint.ruleconfigs` in `.config.luau`.
]],
}
