local storageConfig = require("../../../framework/config/storage")

local NOTIFY_TITLE = "Save Logs"
local LOGS_FOLDER = `{storageConfig.privateFolder}/console-logs`

local function formatLog(log): string
	local kind = log.messageType.Name:gsub("Message", "")
	return `{os.date("%H:%M:%S", log.timestamp)} [{kind}] {log.message}`
end

return {
	client = true,
	action = "savelogs|saveclogs|saveconsolelogs",
	description = "Saves everything in the Roblox console to a file",
	run = function(self)
		local writefile = self:expectExploit("writefile")
		if not writefile then return end

		local lines = {}
		for _, log in self.robloxServices.LogService:GetLogHistory() do
			table.insert(lines, formatLog(log))
		end

		if #lines == 0 then
			self:notify(NOTIFY_TITLE, "the console is empty")
			return
		end

		local makefolder = self.executorEnv.makefolder
		if makefolder then
			pcall(makefolder, storageConfig.privateFolder)
			pcall(makefolder, LOGS_FOLDER)
		end

		local path = `{LOGS_FOLDER}/{game.PlaceId}-{os.time()}.txt`
		local success, failure = pcall(writefile, path, table.concat(lines, "\n"))

		if success then
			self:notify(NOTIFY_TITLE, `saved {#lines} line(s) to {path}`)
		else
			self:notify(NOTIFY_TITLE, `could not save the file: {tostring(failure)}`)
		end
	end
}
