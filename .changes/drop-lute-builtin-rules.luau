return {
	bump = "minor",
	category = "Changes",
	kind = "rules",
	flags = { "Breaking" },
	summary = "Drop `empty_loop`, `if_same_then_else`, `ifs_same_cond`, and `suspicious_reverse_loop`, which are now built into Lute.",
	body = [[
Lute `1.0.1-nightly.20261219` ships `empty_loop`, `if_same_then_else`, `ifs_same_cond`, and `suspicious_reverse_loop` as built-in default rules. CodeQuality removes its copies and their `CodeQuality.Rule` constants (`EmptyLoop`, `IfSameThenElse`, `IfsSameCond`, `SuspiciousReverseLoop`).

Consumers on older Lute nightlies that do not yet include those built-in rules should upgrade Lute alongside this release.
]],
}
