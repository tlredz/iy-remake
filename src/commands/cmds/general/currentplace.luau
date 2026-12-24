--[[
addcmd("jobid", {"copyjobid"}, function(args, speaker)
	toClipboard("roblox://placeId=" .. PlaceId .. "&gameInstanceId=" .. JobId)
end)

addcmd('notifyjobid',{},function(args, speaker)
	notify('JobId / PlaceId',JobId..' / '..PlaceId)
end)

addcmd("joinjobid", {"jjid", "jid"}, function(args, speaker)
	if not args[1] then return notify("Join JobId", "You must provide a JobId.") end
	local success, err = pcall(function()
		TeleportService:TeleportToPlaceInstance(PlaceId, args[1], Players.LocalPlayer)
	end)

    if success then
        notify("Join JobId", "Attempting to join server...")
    else
        notify("Join JobId Error", tostring(err))
    end
end)
]]

return {
	{
		action = "jobid|notifyjobid|copyjobid",
		description = "Shows the current 'JobId'",
		run = function(self) self:notify("Job ID", game.JobId, { copy = true }) end
	},
	{
		action = "placeid|notifyplaceid|copyplaceid",
		description = "Shows the current 'PlaceId'",
		run = function(self) self:notify("Place ID", game.PlaceId, { copy = true }) end
	},
	{
		action = "gameid|notifygameid|copygameid",
		description = "Shows the current 'GameId'",
		run = function(self) self:notify("Game ID", game.GameId, { copy = true }) end
	},
	{
		action = "exit|shutdown|leave",
		description = "Kills roblox process",
		run = function() game:shutdown() end
	}
}
