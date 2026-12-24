-- An ad billboard is a package with one of these parts next to its PackageLink
local function tryDelete(object: Instance)
	if not object:IsA("PackageLink") then return end

	local package = object.Parent
	if not package then return end

	if package:FindFirstChild("AdGuiAdornee") and package.Parent and package.Parent ~= workspace then
		package.Parent:Destroy()
	elseif package:FindFirstChild("ADpart") or package:FindFirstChild("AdGuiAdornee") then
		package:Destroy()
	end
end

return {
	client = true,
	action = "removeads|adblock",
	description = "Automatically removes ad billboards",
	run = function(self)
		if self:isRunning("removeads") then
			self:notify("Remove Ads", "already enabled")
			return
		end

		self:collectGarbage("removeads")

		local garbage = self:createGarbage("removeads")
		garbage.connection = self:connect(workspace.DescendantAdded, function(object)
			task.defer(tryDelete, object)
		end)

		for _, object in workspace:GetDescendants() do
			tryDelete(object)
		end
	end
}
