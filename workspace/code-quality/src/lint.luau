local fs = require("@std/fs")
local json = require("@std/json")
local path = require("@std/path")
local process = require("@std/process")
local system = require("@std/system")

local robloxRulesPath = require("./robloxRulesPath")
local rulesPath = require("./rulesPath")

export type Options = {
	-- A rule file, a folder of rules, or a list of them, to run alongside
	-- Lute's own. Defaults to CodeQuality's rules and Roblox's engine API rules.
	rules: (string | { string })?,
	-- Whether findings fail the call. Defaults to true. A repo that doesn't
	-- pass every rule yet can turn this off to print findings as warnings.
	blocking: boolean?,
}

type LintReport = {
	items: {
		{
			uri: string,
			items: {
				{
					code: string?,
					message: string,
					range: { start: { line: number, character: number } },
				}
			},
		}
	},
}

--[[
	Lints `paths` with `lute lint`, CodeQuality's rules, and Roblox's engine API
	rules, and prints each finding. With `blocking` on, any finding errors. With
	it off, this returns how many findings there were.

	`lute lint` only keeps the last `--rules` flag it's given, so each rule path
	runs in its own pass, with `--no-default-lints` after the first so Lute's
	built-in rules run once. Findings are deduplicated across passes in case the
	repo's `.config.luau` also lists `rulepaths` (which `lute lint` loads on
	every pass).

	`lute lint` exits cleanly even when a rule throws or a file can't be
	parsed. It only prints an error and moves on. So the findings go to a JSON
	report instead of the terminal, and anything `lute lint` still prints means
	it failed, which errors here whether or not `blocking` is on. Files are
	linted one at a time because Lute's parallel linting can crash at random
	(#27). The report's name includes this process's id and a count of the
	calls in it, so lint runs that happen at the same time can't overwrite each
	other's report.
]]
local callCount = 0

local function runPass(paths: { string }, rulePath: string?, includeDefaults: boolean): LintReport
	callCount += 1
	local reportName = `code-quality-lint-{process.pid()}-{callCount}.json`
	local reportPath = path.join(system.tmpdir(), reportName)
	local command = {
		path.format(process.execPath()),
		"lint",
		"--sequential",
		"--json",
		"--output",
		path.format(reportPath),
	}
	if not includeDefaults then
		table.insert(command, "--no-default-lints")
	end
	if rulePath then
		table.insert(command, "--rules")
		table.insert(command, rulePath)
	end
	table.move(paths, 1, #paths, #command + 1, command)

	local result = process.run(command)
	local output = result.stdout .. result.stderr
	if not result.ok or output:find("%S") then
		if fs.exists(reportPath) then
			fs.remove(reportPath)
		end
		error(`lute lint failed:\n{output}`, 3)
	end

	local report = json.deserialize(fs.readFileToString(reportPath)) :: LintReport
	fs.remove(reportPath)
	return report
end

local function lint(paths: { string }, options: Options?): number
	local rulePaths: { string }
	if options and options.rules then
		if typeof(options.rules) == "string" then
			rulePaths = { options.rules }
		else
			rulePaths = options.rules
		end
	else
		rulePaths = { rulesPath, robloxRulesPath.rules }
	end
	local blocking = if options and options.blocking ~= nil then options.blocking else true

	local reports: { LintReport } = {}
	if #rulePaths == 0 then
		table.insert(reports, runPass(paths, nil, true))
	else
		for index, rulePath in rulePaths do
			table.insert(reports, runPass(paths, rulePath, index == 1))
		end
	end

	local findingCount = 0
	local seenCounts: { [string]: number } = {}
	for _, report in reports do
		local passCounts: { [string]: number } = {}
		for _, file in report.items do
			for _, finding in file.items do
				local start = finding.range.start
				local code = finding.code or "lint"
				local key = `{file.uri}\0{start.line}\0{start.character}\0{code}\0{finding.message}`
				local countInPass = (passCounts[key] or 0) + 1
				passCounts[key] = countInPass
				if countInPass > (seenCounts[key] or 0) then
					seenCounts[key] = countInPass
					findingCount += 1
					print(`{file.uri}:{start.line + 1}:{start.character + 1}: [{code}] {finding.message}`)
				end
			end
		end
	end

	if findingCount > 0 then
		if blocking then
			error(`lute lint reported {findingCount} finding(s)`, 2)
		end
		print(`[warn] lute lint reported {findingCount} finding(s)`)
	end

	return findingCount
end

return lint
