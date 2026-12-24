-- Sends a chat message for both chat systems. Same logic as the IY chatMessage helper:
-- the legacy chat takes a SayMessageRequest event, TextChatService takes SendAsync on RBXGeneral.

local rbxServices = require("../../framework/services/rbxServices")

local chatSender = {}

function chatSender.isLegacy(): boolean
	return rbxServices.TextChatService.ChatVersion == Enum.ChatVersion.LegacyChatService
end

-- Returns true when the message was sent. Otherwise returns false and the reason.
function chatSender.send(message: string): (boolean, string?)
	message = tostring(message)

	local success, reason = pcall(function()
		if chatSender.isLegacy() then
			rbxServices.ReplicatedStorage.DefaultChatSystemChatEvents.SayMessageRequest:FireServer(message, "All")
		else
			rbxServices.TextChatService.TextChannels.RBXGeneral:SendAsync(message)
		end
	end)

	return success, if success then nil else tostring(reason)
end

local WHISPER_WAIT = 3 -- seconds for the whisper channel to appear

-- The whisper channel between you and a player: RBXWhisper:id1_id2, with the ids in any order
local function findWhisperChannel(player: Player): TextChannel?
	local channels = rbxServices.TextChatService:FindFirstChild("TextChannels")
	if not channels then return nil end

	local mine, other = rbxServices.Players.LocalPlayer.UserId, player.UserId
	return channels:FindFirstChild(`RBXWhisper:{mine}_{other}`) or channels:FindFirstChild(`RBXWhisper:{other}_{mine}`)
end

-- Sends a private message. Returns true when it was sent. Otherwise returns false and the reason.
-- With TextChatService, /w only opens the whisper channel, and wants the username with an @. The message goes straight to
-- that channel, so it can never end up in the public chat.
function chatSender.whisper(player: Player, message: string): (boolean, string?)
	if chatSender.isLegacy() then
		return chatSender.send(`/w {player.Name} {message}`)
	end

	local channel = findWhisperChannel(player)

	if not channel then
		local opened, reason = chatSender.send(`/w @{player.Name}`)
		if not opened then return false, reason end

		local deadline = os.clock() + WHISPER_WAIT
		repeat
			task.wait(0.1)
			channel = findWhisperChannel(player)
		until channel or os.clock() > deadline
	end

	if not channel then
		return false, `could not open a whisper with {player.Name}`
	end

	local success, reason = pcall(function()
		(channel :: any):SendAsync(message)
	end)
	return success, if success then nil else tostring(reason)
end

return chatSender
