-- src/ui/coreGui.luau
-- Where everything IY draws goes: the hidden folder of the executor (gethui), the CoreGui, or the PlayerGui when the script
-- has no access to the CoreGui (a LocalScript, as in Roblox Studio)

local rbxServices = require("../framework/services/rbxServices")
local executorEnv = require("../framework/environment/executor")
local localPlayer = require("../framework/services/localPlayer")

local function getHiddenGui(): Instance?
	local gethui = executorEnv.gethui
	if typeof(gethui) ~= "function" then return nil end

	local success, folder = pcall(gethui)
	return if success and typeof(folder) == "Instance" then folder else nil
end

-- nil without access. A script can have the service and still not be allowed to read it or put something in it
local function getCoreGui(): Instance?
	local success, parent = pcall(function()
		local coreGui = rbxServices.CoreGui
		local parent = coreGui:FindFirstChild("RobloxGui") or coreGui

		local probe = Instance.new("Folder")
		probe.Parent = parent
		probe:Destroy()

		return parent
	end)

	return if success then parent else nil
end

return getHiddenGui() or getCoreGui() or localPlayer:WaitForChild("PlayerGui")
