-- src/framework/services/fetchService.luau
-- Everything IY reads from the internet. The files of the repo are read from the tag of this version (v0.11.1 reads
-- refs/tags/v0.11.1), not from the main branch. So what a version loads never changes after its release, and main can
-- change without breaking a version that is already out. The tag of a release has to be the text of src/version.luau.
--
-- A version that has no tag yet (local development) reads main instead, and nothing it reads is kept.

local githubConfig = require("../config/github")
local downloads = require("../../storage/downloads")
local logger = require("../../utils/logger")
local pluginFiles = require("../../storage/pluginFiles")
local version = require("../../version")

local ownerName = githubConfig.owner
local repoName = githubConfig.repository

local rawPath = `https://raw.githubusercontent.com/{ownerName}/{repoName}/`
local versionPath = `{rawPath}refs/tags/{version}/`
local mainPath = `{rawPath}refs/heads/main/`

local releasesPath = `https://github.com/{ownerName}/{repoName}/releases/`
local latestDownloadPath = `{releasesPath}latest/download/`
local versionDownloadPath = `{releasesPath}download/{version}/`

local fetchService = {}

local function request(url: string): string
	return game:HttpGet(url)
end

local function cleanPath(path: string): string
	if path:sub(1, 1) == "/" then
		return path:sub(2)
	end

	return path
end

-- the body of a file that does not exist: some executors return it as text instead of raising an error
local function isNotFound(text: string): boolean
	return text == "404: Not Found" or text == "Not Found"
end

-- Returns the text, or nil and true when the server answered that the file does not exist
local function get(base: string, path: string): (string?, boolean?)
	local url = base .. cleanPath(path)
	local success, response = pcall(request, url)

	if not success then
		logger:warn(`failed to fetch http url '{url}':\n\t{response}`)
		return nil, tostring(response):find("404", 1, true) ~= nil
	end

	if type(response) ~= "string" or #response == 0 then
		logger:warn(`empty response from '{url}'`)
		return nil
	end

	if isNotFound(response) then
		logger:warn(`there is no file at '{url}'`)
		return nil, true
	end

	return response
end

-- the URLs of a release asset, for code that fetches it later (queued after a teleport): the one of this version first,
-- then the one of the latest release, for a version that was not released
function fetchService.downloadUrls(name: string): { string }
	return { versionDownloadPath .. cleanPath(name), latestDownloadPath .. cleanPath(name) }
end

-- the text of any URL (the background image, for one). Nothing is kept for it
function fetchService.fetchUrl(url: string): string?
	return (get("", url))
end

-- the text of a file of the repo, as it was when this version was released. The second value is true when it came from
-- the tag of this version, so it can be kept: main is only read when the version has no tag, and it changes
function fetchService.fetch(path: string): (string?, boolean)
	local content, notFound = get(versionPath, path)
	if content ~= nil then
		return content, true
	end

	-- without internet main would fail too, and a tag that did not answer is not a tag that does not exist
	if not notFound then
		return nil, false
	end

	logger:warn(`'{path}' is not in the tag {version}, reading it from main`)
	return (get(mainPath, path)), false
end

-- the text of a file as it is in main right now, for what has to be the newest one (checkVersion)
function fetchService.fetchLatest(path: string): string?
	return (get(mainPath, path))
end

-- the text of a reference file of the plugin docs (plugins/...). It is built into the code by build.bash. A file that
-- is not (added after the last build) is read from the repo, and kept for this version
function fetchService.fetchReference(path: string): string?
	local name = cleanPath(path)

	local built = pluginFiles[name]
	if built ~= nil then
		return built
	end

	local kept = downloads.read("reference", name)
	if kept ~= nil then
		return kept
	end

	local source, pinned = fetchService.fetch(path)
	if source ~= nil and pinned then
		downloads.write("reference", name, source)
	end

	return source
end

-- the name a script is kept under: its path in the repo, without the backups folder it is in
local function scriptName(path: string): string
	return (path:gsub("^backups/", ""))
end

-- compiles the source of a script. Returns the chunk, or nil when it does not compile
local function compile(source: string, path: string, chunkName: string?): (() -> ...any)?
	local chunk, err = loadstring(source, chunkName)

	if chunk == nil then
		logger:warn(`failed to compile '{path}':\n\t{err}`)
		return nil
	end

	return chunk
end

-- loads a script from the repo. The copy kept for this version is used first; when that copy does not compile, the
-- repo is asked again. A script from the tag of this version is kept once it compiles
function fetchService.load(path: string, chunkName: string?): (() -> ...any)?
	local name = scriptName(path)

	local kept = downloads.read("scripts", name)
	if kept ~= nil then
		local chunk = compile(kept, path, chunkName)

		if chunk ~= nil then
			return chunk
		end
	end

	local source, pinned = fetchService.fetch(path)
	if source == nil then
		return nil
	end

	local chunk = compile(source, path, chunkName)

	if chunk ~= nil and pinned then
		downloads.write("scripts", name, source)
	end

	return chunk
end

return fetchService
