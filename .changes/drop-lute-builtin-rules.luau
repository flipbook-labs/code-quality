return {
	bump = "minor",
	category = "Changes",
	kind = "rules",
	flags = { "Breaking" },
	summary = "Drop `empty_loop`, `if_same_then_else`, `ifs_same_cond`, and `suspicious_reverse_loop`, which are now built into Lute.",
	body = [[
Lute `1.0.1-nightly.20261219` ships `empty_loop`, `ifs_same_cond`, and `suspicious_reverse_loop` as built-in default rules, and bundles `if_same_then_else` off by default. CodeQuality removes its copies and their `CodeQuality.Rule` constants (`EmptyLoop`, `IfSameThenElse`, `IfsSameCond`, `SuspiciousReverseLoop`).

Consumers should upgrade Lute alongside this release and set `if_same_then_else = { off = false }` under `lute.lint.ruleconfigs` in `.config.luau` to keep `if_same_then_else` enabled.
]],
}
