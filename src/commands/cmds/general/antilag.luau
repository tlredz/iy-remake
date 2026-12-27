local EDIT_PROPERTIES = {
	BasePart = {
		CastShadow = false,
		Material = Enum.Material.Plastic,
		Reflectance = 0,
		BackSurface = Enum.SurfaceType.SmoothNoOutlines,
		BottomSurface = Enum.SurfaceType.SmoothNoOutlines,
		FrontSurface = Enum.SurfaceType.SmoothNoOutlines,
		LeftSurface = Enum.SurfaceType.SmoothNoOutlines,
		RightSurface = Enum.SurfaceType.SmoothNoOutlines,
		TopSurface = Enum.SurfaceType.SmoothNoOutlines
	},
	Decal = {
		Transparency = 1,
		Texture = ""
	},
	ParticleEmitter = {
		Lifetime = NumberRange.new(0)
	},
	Trail = {
		Lifetime = NumberRange.new(0)
	},
	PostEffect = {
		Enabled = false
	}
}

local DESTROY_OBJECTS = {
	"ForceField",
	"Sparkles",
	"Smoke",
	"Fire",
	"Beam"
}

local TERRAIN_PROPERTIES = {
	WaterWaveSize = 0,
	WaterWaveSpeed = 0,
	WaterReflectance = 0,
	WaterTransparency = 1
}

local LIGHTING_PROPERTIES = {
	GlobalShadows = false,
	FogEnd = 9e9,
	FogStart = 9e9
}

-- Changes the properties of an object and keeps what they were, so unantilag can put them back
local function replaceProperties(saved, object: Instance, properties)
	local original = saved[object] or {}
	saved[object] = original

	for property, value in properties do
		if original[property] == nil then
			original[property] = object[property]
		end
		object[property] = value
	end
end

local function optimizeNewObject(object: Instance)
	if object:IsA("BasePart") then
		object.CastShadow = false
		object.Material = Enum.Material.Plastic
		return
	end

	for _, class in DESTROY_OBJECTS do
		if object:IsA(class) then
			task.defer(object.Destroy, object)
			return
		end
	end
end

local function optimizeGame(self, garbage)
	local saved = garbage.saved
	local terrain = workspace:FindFirstChildWhichIsA("Terrain")

	if terrain then
		replaceProperties(saved, terrain, TERRAIN_PROPERTIES)
	end

	replaceProperties(saved, self.rbxServices.Lighting, LIGHTING_PROPERTIES)
	if self.gameSettings then
		replaceProperties(saved, self.gameSettings.Rendering, { QualityLevel = Enum.QualityLevel.Level01 })
	end

	for _, object in game:GetDescendants() do
		for class, properties in EDIT_PROPERTIES do
			if not object:IsA(class) then continue end

			-- only the effects are kept: keeping every part and texture would use too much memory
			if class == "PostEffect" then
				replaceProperties(saved, object, properties)
				continue
			end

			for property, value in properties do
				object[property] = value
			end
		end
	end

	garbage.connection = self:connect(workspace.DescendantAdded, optimizeNewObject)
end

return {
	{
		client = true,
		action = "antilag|boostfps|lowgraphics",
		description = "Lowers game quality to boost FPS",
		run = function(self)
			-- the saved values stay when it runs again, since the current ones are already the lowered ones
			local garbage = self:registerGarbage("antilag")
			garbage.saved = garbage.saved or {}

			if garbage.connection then
				garbage.connection:Disconnect()
			end

			optimizeGame(self, garbage)
		end
	},
	{
		client = true,
		action = "unantilag|unboostfps|unlowgraphics|highgraphics",
		description = "Turns antilag off and restores lighting, water, effects and quality (materials and textures only come back after rejoining)",
		run = function(self)
			local garbage = self:collectGarbage("antilag")
			if not garbage then
				self:notify("Antilag", "it is not enabled")
				return
			end

			garbage.connection:Disconnect()

			for object, properties in garbage.saved do
				for property, value in properties do
					pcall(function()
						object[property] = value
					end)
				end
			end

			self:notify("Antilag", "disabled. Rejoin to get materials and textures back")
		end
	}
}
