local path = require("@std/path")

local Mod = require("@self/Mod")
local Rule = require("@self/Rule")
local build = require("@self/build")
local lint = require("@self/lint")
local robloxRulesPath = require("@self/robloxRulesPath")
local rulesPath = require("@self/rulesPath")
local transform = require("@self/transform")

export type Mod = Mod.Mod
export type Rule = Rule.Rule
export type BuildOptions = build.Options
export type LintOptions = lint.Options

local CodeQuality = {
	-- CodeQuality's lint and style rule folders. Lute loads the rules in each subfolder.
	RULES_PATH = rulesPath,
	-- The Selene replacement, which catches likely bugs.
	LINT_RULES_PATH = path.format(path.join(rulesPath, "lints")),
	-- The house-style rules.
	STYLE_RULES_PATH = path.format(path.join(rulesPath, "style")),
	-- Roblox's default engine API lint rules (`Roblox/roblox-api-lints`).
	ROBLOX_RULES_PATH = robloxRulesPath.rules,
	-- Roblox's optional engine API lint rules, off by default.
	ROBLOX_OPTIONAL_RULES_PATH = robloxRulesPath.optionalRules,
	-- The code mods, which `lute transform` runs.
	MODS_PATH = path.format(path.join(path.dirname(rulesPath), "mods")),

	Mod = Mod,
	Rule = Rule,
	transform = transform,
	build = build,
	lint = lint,
}

return table.freeze(CodeQuality)
