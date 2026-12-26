-- src/ui/utils/commandLine.luau
-- How a row of the command list is written, so its arguments are not cut at the right side: "name ———— (args)".
-- The first one of these that fits the row is used:
--   1. the arguments on the column they share with the other rows, with their types
--   2. the same with fewer dashes, so they start before the column
--   3. only the names of the arguments, on the column
--   4. only the names, with fewer dashes. When not even this fits, the row can still be dragged to the side
-- No Roblox calls here, so it can be checked on its own

local commandLine = {}

local MIN_DASHES = 1

-- the length of an argument as commandParser:highlightArgType writes it, without its colors
local function argLength(arg, namesOnly: boolean): number
	local name = arg.name -- its spaces are written as "_", so the length is the same
	local optional = if arg.optional then 1 else 0

	if name == nil or name:lower() == arg.kind:lower() then
		return #arg.kind + optional
	end
	if namesOnly then
		return #name + optional
	end
	return #name + 2 + #arg.kind + optional
end

function commandLine.argsLength(args, namesOnly: boolean): number
	if #args == 0 then return 0 end

	local length = 2 + 2 * (#args - 1) -- the brackets and the ", " between the arguments
	for _, arg in args do
		length += argLength(arg, namesOnly)
	end
	return length
end

-- nameLength: letters of the command name. column: where the arguments of the rows on screen start
-- rowChars: letters that fit a row. Returns the number of dashes, and true when only the names are shown
function commandLine.fit(nameLength: number, args, column: number, rowChars: number): (number, boolean)
	local dashes = math.max(column - nameLength - 2, MIN_DASHES)
	if #args == 0 then
		return dashes, false
	end

	for _, namesOnly in { false, true } do
		local free = rowChars - (nameLength + 2 + commandLine.argsLength(args, namesOnly)) -- 2: a space at each side of the dashes
		if free >= MIN_DASHES then
			return math.min(dashes, free), namesOnly
		end
	end

	return MIN_DASHES, true
end

return commandLine
