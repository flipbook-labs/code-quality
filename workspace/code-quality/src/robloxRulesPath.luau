local fs = require("@std/fs")
local luau = require("@std/luau")
local path = require("@std/path")
local process = require("@std/process")

local rulesPath = require("./rulesPath")

local PACKAGE_NAME = "roblox-api-lints"
local PACKAGE_PREFIX = `{PACKAGE_NAME}@`
local PINNED_REV = "456484168ad03415ea335c1f5e3ed11c358488da"
local PINNED_DIR = `{PACKAGE_PREFIX}{PINNED_REV}`
local STORE_PREFIX = "@pkg/"

type LockPackage = {
	name: string?,
	installPath: string?,
	dependencies: { [string]: string }?,
}

type Lockfile = {
	packages: { [string]: LockPackage }?,
}

local function hasRulesFolder(candidate: path.Path): boolean
	return fs.exists(path.join(candidate, "rules"))
end

local function resolveInstallPath(baseDir: path.Path, installPath: string): path.Path
	if installPath:sub(1, #STORE_PREFIX) == STORE_PREFIX then
		return path.join(process.homedir(), ".loom", "store", installPath:sub(#STORE_PREFIX + 1))
	end
	if path.isAbsolute(installPath) then
		return path.parse(installPath)
	end
	return path.join(baseDir, installPath)
end

local function findInLockfile(dir: path.Path): path.Path?
	local lockPath = path.join(dir, "pkg.lock.luau")
	if not fs.exists(lockPath) then
		return nil
	end

	local ok, loaded = pcall(function(): unknown
		return luau.loadModule(lockPath)
	end)
	if not ok or typeof(loaded) ~= "table" then
		return nil
	end

	local packages = (loaded :: Lockfile).packages
	if typeof(packages) ~= "table" then
		return nil
	end

	local packageKey: string? = nil
	for _, entry in packages do
		if (entry.name == "code-quality" or entry.name == "CodeQuality") and entry.dependencies then
			local depKey = entry.dependencies[PACKAGE_NAME]
			if depKey then
				packageKey = depKey
				break
			end
		end
	end

	if not packageKey and packages[PINNED_DIR] then
		packageKey = PINNED_DIR
	end

	if not packageKey then
		for key, entry in packages do
			if entry.name == PACKAGE_NAME then
				packageKey = key
				break
			end
		end
	end

	if not packageKey then
		return nil
	end

	local vendored = path.join(dir, ".lpm", packageKey)
	if hasRulesFolder(vendored) then
		return vendored
	end

	local entry = packages[packageKey]
	if entry and entry.installPath then
		local installed = resolveInstallPath(dir, entry.installPath)
		if hasRulesFolder(installed) then
			return installed
		end
	end

	return nil
end

local function findInVendoredDir(dir: path.Path): path.Path?
	local lpmDir = path.join(dir, ".lpm")
	if not fs.exists(lpmDir) or fs.type(lpmDir) ~= "dir" then
		return nil
	end

	local pinned = path.join(lpmDir, PINNED_DIR)
	if hasRulesFolder(pinned) then
		return pinned
	end

	local matches: { string } = {}
	for _, entry in fs.listDirectory(lpmDir) do
		if entry.name == PACKAGE_NAME or entry.name:sub(1, #PACKAGE_PREFIX) == PACKAGE_PREFIX then
			table.insert(matches, entry.name)
		end
	end
	table.sort(matches)

	for _, name in matches do
		local candidate = path.join(lpmDir, name)
		if hasRulesFolder(candidate) then
			return candidate
		end
	end

	return nil
end

local function findFrom(startDir: path.Path): path.Path?
	local current = path.resolve(startDir)
	while true do
		local found = findInLockfile(current) or findInVendoredDir(current)
		if found then
			return found
		end

		local parent = path.dirname(current)
		if path.format(parent) == path.format(current) then
			return nil
		end
		current = parent
	end
end

--[[
	Locates the installed `roblox-api-lints` package folder, checking ancestors
	of CodeQuality first (covering both vendored `.lpm/` layouts and this repo's
	workspace layout) and then ancestors of the working directory (covering
	non-vendored `~/.loom/store` installs).
]]
local function findPackageRoot(searchDirs: { path.Path }): path.Path?
	for _, dir in searchDirs do
		local found = findFrom(dir)
		if found then
			return found
		end
	end
	return nil
end

local packageRoot = path.parse(path.dirname(path.dirname(rulesPath)))
local robloxRoot = findPackageRoot({ packageRoot, process.cwd() })
if not robloxRoot then
	error(
		`Could not locate \`{PACKAGE_NAME}\` rules. Run \`lute pkg install --vendor\` (or \`lute pkg install\`) first.`
	)
end

return table.freeze({
	rules = path.format(path.join(robloxRoot, "rules")),
	optionalRules = path.format(path.join(robloxRoot, "optional_rules")),
	pinnedRev = PINNED_REV,
	findPackageRoot = findPackageRoot,
})
