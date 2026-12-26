-- Run from the project root: lune run src/tests/fetchService_test.luau
-- What a version downloads has to come from its own tag, and only main is read when the version has no tag.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local passed = 0
local function check(name, value)
	assert(value, "FAIL: " .. name)
	passed += 1
end

local function module(path, deps, globals)
	local environment = table.clone(globals or {})
	environment.require = function(name)
		assert(deps[name] ~= nil, "unmocked dependency: " .. name)
		return deps[name]
	end
	return luau.load(fs.readFile("src/" .. path .. ".luau"), {
		environment = environment, injectGlobals = true, debugName = path,
	})()
end

local RAW = "https://raw.githubusercontent.com/me/repo/"
local TAG = RAW .. "refs/tags/v1.2.3/"
local MAIN = RAW .. "refs/heads/main/"
local RELEASES = "https://github.com/me/repo/releases/"

-- pages: url -> text, or a function that raises an error
local function newService(pages)
	local asked, kept = {}, {}
	local service = module("framework/services/fetchService", {
		["../config/github"] = { owner = "me", repository = "repo" },
		["../../storage/downloads"] = {
			read = function(kind, name) return kept[kind .. "/" .. name] end,
			write = function(kind, name, content) kept[kind .. "/" .. name] = content end,
		},
		["../../utils/logger"] = { warn = function() end },
		["../../storage/pluginFiles"] = { ["plugins/types.luau"] = "built in" },
		["../../version"] = "v1.2.3",
	}, {
		loadstring = function(source, name)
			local ok, chunk = pcall(luau.load, source, { debugName = name })
			if ok then return chunk end
			return nil, chunk
		end,
		game = { HttpGet = function(_, url)
			table.insert(asked, url)
			local page = pages[url]
			if type(page) == "function" then return page() end
			if page == nil then error("HTTP 404 (Not Found)") end
			return page
		end },
	})
	return service, asked, kept
end

-- a released version
local service, asked, kept = newService({ [TAG .. "backups/a.luau"] = "return 'old'", [MAIN .. "backups/a.luau"] = "return 'new'" })
check("a released version loads the script of its tag", service.load("backups/a.luau")() == "old")
check("main is not asked", #asked == 1 and asked[1] == TAG .. "backups/a.luau")
check("the script is kept for the version", kept["scripts/a.luau"] == "return 'old'")
service.load("backups/a.luau")
check("the kept copy needs no request", #asked == 1)

-- a version without a tag
for name, missing in { ["an error"] = false, ["a 404 text"] = "404: Not Found" } do
	service, asked, kept = newService({ [TAG .. "backups/a.luau"] = missing or nil, [MAIN .. "backups/a.luau"] = "return 'new'" })
	check(`without a tag ({name}) main is read`, service.load("backups/a.luau")() == "new")
	check(`what comes from main is not kept ({name})`, next(kept) == nil)
end

-- no internet
service, asked = newService({ [TAG .. "backups/a.luau"] = function() error("timeout") end, [MAIN .. "backups/a.luau"] = "return 'new'" })
check("a tag that does not answer is not replaced by main", service.load("backups/a.luau") == nil and #asked == 1)

-- the plugin docs and the latest version
service, asked = newService({ [MAIN .. "src/version.luau"] = 'return "v9.0.0"' })
check("the plugin docs are built in", service.fetchReference("plugins/types.luau") == "built in" and #asked == 0)
check("fetchLatest reads main", service.fetchLatest("/src/version.luau") == 'return "v9.0.0"')

-- the plugin docs built by build.bash are the same as the files
local built = luau.load(fs.readFile("src/storage/pluginFiles.luau"))()
for path, text in built do
	check(`{path} is up to date in pluginFiles (run build.bash)`, fs.readFile(path) == text)
end

-- keepiy: after a teleport the same version runs, not the latest one
local function teleport(pages, localFile)
	local queued, onTeleport
	local keepiy = module("commands/systems/keepiy", {
		["../../framework/environment/executor"] = { queueteleport = function(code) queued = code end },
		["../../framework/services/connectionService"] = { Connect = function(_, _, callback) onTeleport = callback end },
		["../../framework/services/rbxServices"] = { Players = { LocalPlayer = {} } },
		["../../framework/services/fetchService"] = service,
		["../../framework/config/commands/keepiy"] = module("framework/config/commands/keepiy", {}),
		["../../storage/data/settings"] = { getValue = function() return true end },
		["../../utils/logger"] = { warn = function() end },
	})
	keepiy.start()
	onTeleport()

	local ran = {}
	luau.load(queued, { injectGlobals = true, environment = {
		readfile = function() return localFile or error("no file") end,
		game = { HttpGet = function(_, url) return pages[url] or "Not Found" end },
		loadstring = function(source)
			if source:sub(1, 3) ~= "run" then return nil end
			return function() table.insert(ran, source) end
		end,
	} })()
	return table.concat(ran, ",")
end

local SAME = RELEASES .. "download/v1.2.3/compiled.luau"
local LATEST = RELEASES .. "latest/download/compiled.luau"
check("a teleport keeps the version", teleport({ [SAME] = "run same", [LATEST] = "run latest" }) == "run same")
check("a version without a release uses the latest one", teleport({ [LATEST] = "run latest" }) == "run latest")
check("the local bundle comes first", teleport({ [SAME] = "run same" }, "run local") == "run local")
check("nothing runs without internet", teleport({}) == "")

print(`{passed} fetch checks passed`)
