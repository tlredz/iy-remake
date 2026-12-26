-- src/ui/services/assetsService.luau
-- The images of the icons. An icon has a name (ui/themes/icons/interface), and its image is, in this order:
--   1. the legacy file of the icon (assets/legacy, the icons of the original IY), when the Use legacy icons box is on
--      and the icon has one (ui/themes/icons/legacy)
--   2. the Roblox asset id of the icon table
--   3. the file of the icon (assets/remake), for an icon that has no id yet, or whose id does not load (deleted, in
--      moderation, restricted, or the id of a decal). Each id is checked once, when its icon is first used
-- Each file is looked for in three places, in this order:
--   a. the copy kept for this version (the IY folder, see storage/downloads)
--   b. the copy built into the code (ui/themes/icons/raw, made by build.bash), so no request is needed
--   c. the repo, asked for only when the copy built into the code does not have the file
-- A file that is found is kept for this version, and the executor turns it into an image (getcustomasset). An executor
-- without getcustomasset only has the ids.
-- The icons on screen are drawn again when the choice changes (refresh: the Use legacy icons box calls it).

local executorEnv = require("../../framework/environment/executor")
local frameworkSettings = require("../../framework/settings")
local settingsData = require("../../storage/data/settings")
local fileSystem = require("../../storage/fileSystem")
local downloads = require("../../storage/downloads")
local fetchService = require("../../framework/services/fetchService")
local rbxServices = require("../../framework/services/rbxServices")
local base64 = require("../../utils/base64")
local logger = require("../../utils/logger")

local assets = require("../themes/icons/interface")
local legacyFiles = require("../themes/icons/legacy")
local builtFiles = require("../themes/icons/raw")

local IMAGE_PATH = frameworkSettings.storage.imagePath
local LEGACY_KEY = frameworkSettings.ui.legacyIconsKey

local ContentProvider = rbxServices.ContentProvider

local assetsService = {}

-- every object that shows an icon -> the name of that icon. Weak keys: an object that is gone is forgotten
local shown = setmetatable({}, { __mode = "k" })
-- the image of each icon for each choice ("legacy|name" or "new|name"), once it is known
local images = {}
-- the choices being loaded right now, so each one is loaded once
local loading = {}
-- the icons whose id was checked: true when it loads (or is being checked), false when it does not
local idLoads = {}

-- true when the legacy box is on and the icon has a legacy file
local function usesLegacy(iconName: string): boolean
	return settingsData:getValue(LEGACY_KEY) == true and legacyFiles[iconName] ~= nil
end

local function choiceOf(iconName: string, legacy: boolean): string
	return `{if legacy then "legacy" else "new"}|{iconName}`
end

-- the image of an icon from its Roblox asset id, or nil when it has no id yet or the id does not load
local function idImage(iconName: string): string?
	local assetId = assets[iconName]

	if type(assetId) ~= "number" or idLoads[iconName] == false then
		return nil
	end

	return `rbxassetid://{assetId}`
end

-- the custom asset of a file (folder, name), or nil when no copy of it can be had
local function fileImage(folder: string, name: string): string?
	local fileName = `{folder}/{name}.png`
	local keptPath = downloads.path("assets", fileName)

	if downloads.has("assets", fileName) then
		return fileSystem:getCustomAsset(keptPath)
	end

	local built = builtFiles[folder]
	local bytes = if built then built[name] else nil

	if bytes ~= nil then
		bytes = base64.decode(bytes)
	else
		bytes = fetchService.fetch(IMAGE_PATH:format(folder, name))
	end

	if bytes == nil then
		return nil
	end

	downloads.write("assets", fileName, bytes)
	logger:log(`created a file to asset: '{keptPath}'`)

	return fileSystem:getCustomAsset(keptPath)
end

-- the image an icon gets from its files: the legacy one, or the new one when the icon has no id
local function resolveImage(iconName: string, legacy: boolean): string?
	local image = if legacy then fileImage("legacy", legacyFiles[iconName]) else nil
	return image or idImage(iconName) or fileImage("remake", iconName)
end

-- the image of an icon as it is now, or nil while it is being loaded (it is set on every object of the icon when ready)
local function imageFor(iconName: string): string?
	local canUseFiles = type(executorEnv.getcustomasset) == "function"
	local legacy = usesLegacy(iconName)

	-- the id needs no file, so it is ready at once
	if not legacy or not canUseFiles then
		local image = idImage(iconName)
		if image or not canUseFiles then
			return image
		end
	end

	local choice = choiceOf(iconName, legacy)

	local known = images[choice]
	if known ~= nil then
		return known
	end

	if loading[choice] then
		return nil
	end

	loading[choice] = true

	task.defer(function()
		-- a file that failed is not remembered, so it is looked for again the next time the icon is used
		local success, image = pcall(resolveImage, iconName, legacy)
		loading[choice] = nil

		if not success then
			logger:warn(`failed to load the icon '{iconName}':\n\t{image}`)
			image = idImage(iconName)
		end

		if image == nil then
			return
		end

		images[choice] = image

		for object, name in shown do
			if choiceOf(name, usesLegacy(name)) == choice then
				object.Image = image
			end
		end
	end)

	return nil
end

-- looks once if the id of an icon loads. When it does not, the icon is drawn again, now from its file
local function checkId(iconName: string)
	local image = idImage(iconName)

	if image == nil or idLoads[iconName] ~= nil or type(executorEnv.getcustomasset) ~= "function" then
		return
	end

	idLoads[iconName] = true

	task.spawn(function()
		local status = nil
		pcall(function()
			ContentProvider:PreloadAsync({ image }, function(_, result)
				status = result
			end)
		end)

		if status == Enum.AssetFetchStatus.Success then
			return
		end

		logger:warn(`the id of the icon '{iconName}' did not load ({image}, {if status then status.Name else "no answer"}), using its file`)
		idLoads[iconName] = false

		local choice = choiceOf(iconName, true)
		if images[choice] == image then
			images[choice] = nil
		end

		for object, name in shown do
			if name == iconName then
				object.Image = imageFor(iconName) or ""
			end
		end
	end)
end

-- sets the image of an icon on an object, and keeps the object so it is drawn again when the choice changes
function assetsService:loadImage(object: any, iconName: string)
	logger:assert(assets[iconName] ~= nil, `invalid asset name: {iconName}`)

	shown[object] = iconName
	object.Image = imageFor(iconName) or ""
	checkId(iconName)
end

-- draws every icon on screen again, for the choice in use now (the Use legacy icons box calls this)
function assetsService:refresh()
	for object, iconName in shown do
		object.Image = imageFor(iconName) or ""
	end
end

return assetsService
