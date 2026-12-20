-- Runs `lint` through the real `lute lint`, on files in a temporary folder.

local fs = require("@std/fs")
local path = require("@std/path")
local process = require("@std/process")
local system = require("@std/system")
local test = require("@std/test")

local lint = require("./lint")
local robloxRulesPath = require("./robloxRulesPath")
local rulesPath = require("./rulesPath")

local root = path.join(system.tmpdir(), `code-quality-lint-spec-{os.time()}-{math.random(1, 1e9)}`)
local packageRoot = path.dirname(path.dirname(rulesPath))

local function writeFile(relative: string, contents: string): string
	local file = path.join(root, relative)
	fs.createDirectory(path.dirname(file), { makeParents = true })
	fs.writeStringToFile(file, contents)
	return path.format(file)
end

local ESCAPE_RULE = path.format(path.join(rulesPath, "lints", "badStringEscape.luau"))
local NO_ANY_RULE = path.format(path.join(rulesPath, "style", "noAny.luau"))

test.suite("lint", function(suite)
	suite:afterAll(function()
		if fs.exists(root) then
			fs.removeDirectory(root, { recursive = true })
		end
	end)

	suite:case("returns no findings for a clean file", function(assert)
		local file = writeFile("clean.luau", "local x = 1\nreturn x\n")
		assert.eq(lint({ file }, { rules = ESCAPE_RULE }), 0)
	end)

	suite:case("counts findings without failing when blocking is off", function(assert)
		local file = writeFile("escape.luau", 'return "\\q"\n')
		assert.eq(lint({ file }, { rules = ESCAPE_RULE, blocking = false }), 1)
	end)

	suite:case("fails on findings by default", function(assert)
		local file = writeFile("escape-blocking.luau", 'return "\\q"\n')
		assert.throws(function()
			lint({ file }, { rules = ESCAPE_RULE })
		end)
	end)

	suite:case("fails when a rule throws", function(assert)
		local rule = writeFile("rules/throws.luau", 'return { name = "throws", lint = function() error("boom") end }\n')
		local file = writeFile("any.luau", "return nil\n")
		assert.throws(function()
			lint({ file }, { rules = rule, blocking = false })
		end)
	end)

	suite:case("runs both CodeQuality and Roblox rules by default without duplicating overlap", function(assert)
		local file = writeFile(
			"combined.luau",
			'local part: any = Instance.new("NotAClass")\nVector3.new(1, 2, 3)\nreturn part\n'
		)
		-- Expects `no_any` from CodeQuality, `invalid_class_name` from Roblox,
		-- and `unused_return_value` (not duplicated by `must_use`) from Roblox.
		assert.eq(lint({ file }, { blocking = false }), 3)
	end)

	suite:case("keeps Roblox optional rules off by default", function(assert)
		local file = writeFile("optional-off.luau", 'local child = workspace:WaitForChild("Part")\nreturn child\n')
		assert.eq(lint({ file }, { blocking = false }), 0)
	end)

	suite:case("accepts a list of rule paths without duplicating default lints", function(assert)
		local file = writeFile("multi-rules.luau", 'local x: any = "\\q"\nlocal y = 1 / 0\nreturn x, y\n')
		-- Expects `bad_string_escape`, `no_any`, and Lute's built-in `divide_by_zero` once.
		assert.eq(lint({ file }, { rules = { ESCAPE_RULE, NO_ANY_RULE }, blocking = false }), 3)
	end)

	suite:case("respects .config.luau ruleconfigs and deduplicates .config.luau rulepaths", function(assert)
		local project = path.join(root, "configured-project")
		fs.createDirectory(project, { makeParents = true })
		local optionalRule = path.format(path.join(robloxRulesPath.optionalRules, "wait_for_child_no_timeout"))
		fs.writeStringToFile(
			path.join(project, ".config.luau"),
			`return \{\n\tluau = \{\n\t\taliases = \{ CodeQuality = "{path.format(packageRoot)}" \},\n\t\},\n\tlute = \{\n\t\tlint = \{\n\t\t\trulepaths = \{ "{optionalRule}" \},\n\t\t\truleconfigs = \{\n\t\t\t\trestricted_security = \{ options = \{ context = "plugin" \} \},\n\t\t\t\},\n\t\t\},\n\t\},\n\}\n`
		)
		-- Uses a PluginSecurity call (silenced by `context = "plugin"`) and an
		-- un-timed `WaitForChild` (flagged once by the optional rule in `rulepaths`).
		fs.writeStringToFile(
			path.join(project, "plugin.luau"),
			'local Selection = game:GetService("Selection")\n'
				.. 'local child = workspace:WaitForChild("Part")\n'
				.. "return Selection:Get(), child\n"
		)
		fs.writeStringToFile(
			path.join(project, "run.luau"),
			'local CodeQuality = require("@CodeQuality")\n'
				.. 'local count = CodeQuality.lint({ "plugin.luau" }, { blocking = false })\n'
				.. 'print("COUNT=" .. tostring(count))\n'
		)

		local result = process.run(
			{ path.format(process.execPath()), "run", "run.luau" },
			{ cwd = path.format(project) }
		)
		assert.eq(result.stderr, "")
		assert.eq(result.ok, true)
		assert.strContains(result.stdout, "[wait_for_child_no_timeout]")
		assert.strNotContains(result.stdout, "[restricted_security]")
		assert.strContains(result.stdout, "COUNT=1")
	end)
end)
