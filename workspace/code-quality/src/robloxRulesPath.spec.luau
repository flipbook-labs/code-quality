local fs = require("@std/fs")
local luau = require("@std/luau")
local path = require("@std/path")
local system = require("@std/system")
local test = require("@std/test")

local robloxRulesPath = require("./robloxRulesPath")
local rulesPath = require("./rulesPath")

local root = path.join(system.tmpdir(), `code-quality-roblox-rules-spec-{os.time()}-{math.random(1, 1e9)}`)

type Manifest = {
	package: {
		dependencies: {
			["roblox-api-lints"]: {
				rev: string,
			},
		},
	},
}

local function writeFile(relative: string, contents: string): path.Path
	local file = path.join(root, relative)
	fs.createDirectory(path.dirname(file), { makeParents = true })
	fs.writeStringToFile(file, contents)
	return file
end

test.suite("robloxRulesPath", function(suite)
	suite:afterAll(function()
		if fs.exists(root) then
			fs.removeDirectory(root, { recursive = true })
		end
	end)

	suite:case("resolves the installed rules and optional_rules folders", function(assert)
		assert.eq(path.isAbsolute(robloxRulesPath.rules), true)
		assert.eq(path.isAbsolute(robloxRulesPath.optionalRules), true)
		assert.eq(fs.exists(path.join(robloxRulesPath.rules, "deprecated_api", "init.luau")), true)
		assert.eq(fs.exists(path.join(robloxRulesPath.optionalRules, "wait_for_child_no_timeout", "init.luau")), true)
	end)

	suite:case("matches the revision pinned in pkg.luau", function(assert)
		local manifestPath = path.join(path.dirname(path.dirname(rulesPath)), "pkg.luau")
		local manifest = luau.loadModule(manifestPath) :: Manifest
		assert.eq(robloxRulesPath.pinnedRev, manifest.package.dependencies["roblox-api-lints"].rev)
	end)

	suite:case("finds a vendored sibling inside .lpm without a lockfile", function(assert)
		local consumer = path.join(root, "vendored-only")
		writeFile("vendored-only/.lpm/code-quality@v0.10.0/init.luau", "return {}\n")
		writeFile("vendored-only/.lpm/roblox-api-lints@abc123/rules/deprecated_api/init.luau", "return {}\n")

		local found = robloxRulesPath.findPackageRoot({ path.join(consumer, ".lpm", "code-quality@v0.10.0") })
		assert.neq(found, nil)
		assert.eq(
			path.format(found :: path.Path),
			path.format(path.resolve(path.join(consumer, ".lpm", "roblox-api-lints@abc123")))
		)
	end)

	suite:case("prefers the pinned revision over an older vendored folder without a lockfile", function(assert)
		local consumer = path.join(root, "vendored-multiple")
		local pinnedFolder = `roblox-api-lints@{robloxRulesPath.pinnedRev}`
		writeFile("vendored-multiple/.lpm/code-quality@v0.10.0/init.luau", "return {}\n")
		writeFile("vendored-multiple/.lpm/roblox-api-lints@0000000/rules/deprecated_api/init.luau", "return {}\n")
		writeFile(`vendored-multiple/.lpm/{pinnedFolder}/rules/deprecated_api/init.luau`, "return {}\n")

		local found = robloxRulesPath.findPackageRoot({ path.join(consumer, ".lpm", "code-quality@v0.10.0") })
		assert.neq(found, nil)
		assert.eq(path.format(found :: path.Path), path.format(path.resolve(path.join(consumer, ".lpm", pinnedFolder))))
	end)

	suite:case("prefers the version pinned by pkg.lock.luau when multiple vendored folders exist", function(assert)
		local consumer = path.join(root, "locked-vendored")
		writeFile("locked-vendored/.lpm/code-quality@v0.10.0/init.luau", "return {}\n")
		writeFile("locked-vendored/.lpm/roblox-api-lints@aaa111/rules/deprecated_api/init.luau", "return {}\n")
		writeFile("locked-vendored/.lpm/roblox-api-lints@zzz999/rules/deprecated_api/init.luau", "return {}\n")
		writeFile(
			"locked-vendored/pkg.lock.luau",
			[[return {
				packages = {
					["code-quality@v0.10.0"] = {
						name = "code-quality",
						dependencies = {
							["roblox-api-lints"] = "roblox-api-lints@zzz999",
						},
					},
					["roblox-api-lints@zzz999"] = {
						name = "roblox-api-lints",
						installPath = "@pkg/nonexistent/src",
					},
				},
			}]]
		)

		local found = robloxRulesPath.findPackageRoot({ path.join(consumer, ".lpm", "code-quality@v0.10.0") })
		assert.neq(found, nil)
		assert.eq(
			path.format(found :: path.Path),
			path.format(path.resolve(path.join(consumer, ".lpm", "roblox-api-lints@zzz999")))
		)
	end)

	suite:case("falls back to pkg.lock.luau installPath when not vendored", function(assert)
		local consumer = path.join(root, "lockfile-install-path")
		local storeDir = path.resolve(path.join(root, "fake-store", "roblox-api-lints", "src"))
		writeFile("fake-store/roblox-api-lints/src/rules/deprecated_api/init.luau", "return {}\n")
		writeFile(
			"lockfile-install-path/pkg.lock.luau",
			`return \{\n\tpackages = \{\n\t\t["roblox-api-lints@abc123"] = \{\n\t\t\tname = "roblox-api-lints",\n\t\t\tinstallPath = "{path.format(
				storeDir
			)}",\n\t\t\},\n\t\},\n\}\n`
		)

		local found = robloxRulesPath.findPackageRoot({ consumer })
		assert.neq(found, nil)
		assert.eq(path.format(found :: path.Path), path.format(storeDir))
	end)

	suite:case("returns nil when no roblox-api-lints install exists", function(assert)
		local empty = path.join(root, "empty")
		fs.createDirectory(empty, { makeParents = true })
		assert.eq(robloxRulesPath.findPackageRoot({ empty }), nil)
	end)
end)
