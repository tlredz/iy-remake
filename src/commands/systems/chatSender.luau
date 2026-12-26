-- Sends a chat message for both chat systems. Same logic as the IY chatMessage helper:
-- the legacy chat takes a SayMessageRequest event, TextChatService takes SendAsync on RBXGeneral.

local rbxServices = require("../../framework/services/rbxServices")

local chatSender = {}

function chatSender.isLegacy(): boolean
	return rbxServices.TextChatService.ChatVersion == Enum.ChatVersion.LegacyChatService
end

-- why a message was not sent, by the name of its TextChatMessageStatus. Success and Sending are not failures
local FAILURES = {
	InvalidPrivacySettings = "chat is blocked on your account",
	InvalidTextChannelPermissions = "you can not talk in this chat",
	Floodchecked = "you are sending messages too fast",
	TextFilterFailed = "Roblox could not filter the message",
	MessageTooLong = "the message is too long",
	ModerationTimeout = "your chat is on a timeout",
	Unknown = "Roblox refused the message",
}

-- the reason a TextChatMessage was not sent, or nil when it was (or is still being sent)
function chatSender.failureOf(textChatMessage: any): string?
	local status = textChatMessage and textChatMessage.Status
	return if status then FAILURES[status.Name] else nil
end

-- Returns true when the message was sent. Otherwise returns false and the reason. A refused message is not an error of
-- SendAsync: it is only told by the status of the TextChatMessage it returns
function chatSender.send(message: string): (boolean, string?)
	message = tostring(message)
	local refused = nil

	local success, reason = pcall(function()
		if chatSender.isLegacy() then
			rbxServices.ReplicatedStorage.DefaultChatSystemChatEvents.SayMessageRequest:FireServer(message, "All")
		else
			refused = chatSender.failureOf(rbxServices.TextChatService.TextChannels.RBXGeneral:SendAsync(message))
		end
	end)

	if not success then
		return false, tostring(reason)
	end
	return refused == nil, refused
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

	local success, result = pcall(function()
		return (channel :: any):SendAsync(message)
	end)
	if not success then
		return false, tostring(result)
	end

	local refused = chatSender.failureOf(result)
	return refused == nil, refused
end

return chatSender
