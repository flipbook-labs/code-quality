return {
	package = {
		name = "CodeQuality",
		version = "0.10.0",
		files = {
			"/init.luau",
			"/src/**",
			"/src/.config.luau",
			"!**/*.spec.luau",
		},
		dependencies = {
			["roblox-api-lints"] = {
				rev = "456484168ad03415ea335c1f5e3ed11c358488da",
				sourceKind = "github",
				source = "https://github.com/Roblox/roblox-api-lints",
			},
		},
	},
}
