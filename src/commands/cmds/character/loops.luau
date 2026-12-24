local objectDecoy = require("../../systems/objectDecoy")

local function applyWalkSpeed(humanoid: Humanoid, speed: number)
	objectDecoy.setProperty(humanoid, "WalkSpeed", speed)
end

local function applyJumpPower(humanoid: Humanoid, power: number)
	-- A game that uses JumpHeight measures the jump in studs, so 50 would be a huge jump there
	objectDecoy.setProperty(humanoid, "UseJumpPower", true)
	objectDecoy.setProperty(humanoid, "JumpPower", power)
end

local function stopLoop(self, garbageName: string)
	local garbage = self:collectGarbage(garbageName)
	if garbage and garbage.connections then
		for _, connection in garbage.connections do
			connection:Disconnect()
		end
	end
end

-- Keeps a humanoid value set, whenever one of `properties` changes, including after the character respawns.
local function startLoop(self, garbageName: string, properties: { string }, apply: (Humanoid, number) -> (), value: number)
	stopLoop(self, garbageName)
	
	local garbage = self:createGarbage(garbageName)
	garbage.connections = {}
	
	local function watch(humanoid: Humanoid)
		apply(humanoid, value)
		for _, property in properties do
			table.insert(garbage.connections, self:connect(humanoid:GetPropertyChangedSignal(property), function()
				apply(humanoid, value)
			end))
		end
	end
	
	local humanoid = self.playerService:getHumanoid()
	if humanoid then
		watch(humanoid)
	end
	
	table.insert(garbage.connections, self:connect(self.localPlayer.CharacterAdded, function(character)
		watch(character:WaitForChild("Humanoid"))
	end))
end

return {
	{
		action = "loopspeed|loopws",
		description = "Keeps your walk speed set, even after respawning (default is 16)",
		args = { kind = "number", name = "walk speed", optional = true },
		run = function(self, args)
			startLoop(self, "loopspeed", { "WalkSpeed" }, applyWalkSpeed, args:nextValue() or 16)
		end
	},
	{
		action = "unloopspeed|unloopws",
		description = "Stops the walk speed loop",
		run = function(self)
			stopLoop(self, "loopspeed")
		end
	},
	{
		action = "loopjumppower|loopjp|loopjpower",
		description = "Keeps your jump power set, even after respawning (default is 50)",
		args = { kind = "number", name = "jump power", optional = true },
		run = function(self, args)
			startLoop(self, "loopjumppower", { "JumpPower", "UseJumpPower" }, applyJumpPower, args:nextValue() or 50)
		end
	},
	{
		action = "unloopjumppower|unloopjp|unloopjpower",
		description = "Stops the jump power loop",
		run = function(self)
			stopLoop(self, "loopjumppower")
		end
	}
}
