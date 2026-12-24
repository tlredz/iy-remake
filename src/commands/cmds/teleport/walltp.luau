local function stopWallTp(self)
	local garbage = self:collectGarbage("walltp")
	if not garbage then return end

	if garbage.connection then
		garbage.connection:Disconnect()
	end
	garbage.spawned:Disconnect()
end

return {
	{
		action = "walltp",
		description = "Teleports you above/over any wall you run into",
		run = function(self)
			stopWallTp(self)

			local garbage = self:createGarbage("walltp")

			local function onTouched(hit)
				local root = self.playerService:getRootPart()
				local humanoid = self.playerService:getHumanoid()
				if not (root and humanoid and hit.Parent) then return end
				if not hit:IsA("BasePart") then return end
				if hit.Position.Y <= root.Position.Y - humanoid.HipHeight then return end

				local look = root.CFrame.LookVector
				local hitRoot = hit.Parent:FindFirstChild("HumanoidRootPart")
				if hitRoot then
					self.playerService:setRootCFrame(hit.CFrame * CFrame.new(look.X, hitRoot.Size.Z / 2 + humanoid.HipHeight, look.Z))
				else
					self.playerService:setRootCFrame(hit.CFrame * CFrame.new(look.X, hit.Size.Y / 2 + humanoid.HipHeight, look.Z))
				end
			end

			local function watch(character: Model)
				local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
				if torso then
					garbage.connection = self:connect(torso.Touched, onTouched)
				end
			end

			-- A new character has a new torso, so it keeps working after you respawn
			garbage.spawned = self:connect(self.localPlayer.CharacterAdded, function(character)
				character:WaitForChild("HumanoidRootPart", 10)
				task.wait()
				if self:getGarbage("walltp") == garbage then
					watch(character)
				end
			end)

			local character = self.playerService:getCharacter()
			if character then
				watch(character)
			end
		end
	},
	{
		action = "nowalltp|unwalltp",
		description = "Disables walltp",
		run = function(self)
			stopWallTp(self)
		end
	}
}
