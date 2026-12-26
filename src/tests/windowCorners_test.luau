-- Run from the project root: lune run src/tests/windowCorners_test.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local config = luau.load(fs.readFile("src/framework/config/ui/corners.luau"))()

local deps = {
	["../services/createService"] = {},
	["../../framework/services/connectionService"] = {},
	["../../framework/config/ui/corners"] = config,
}
local windowCorners = luau.load(fs.readFile("src/ui/utils/windowCorners.luau"), {
	injectGlobals = true,
	environment = { UDim = roblox.UDim, require = function(name) return deps[name] end },
})()

local passed = 0
local SCREEN = { X = 800, Y = 360 }

-- expected: the corners that are rounded, in the order top left, top right, bottom left, bottom right
local function check(name, x, y, width, height, expected)
	local r = windowCorners.compute({ X = x, Y = y }, { X = width, Y = height }, SCREEN)
	local got = ""
	for _, corner in { "topLeft", "topRight", "bottomLeft", "bottomRight" } do
		got ..= if r[corner] then "1" else "0"
	end
	assert(got == expected, `FAIL: {name} (expected {expected}, got {got})`)
	passed += 1
end

check("away from the edges", 300, 60, 250, 220, "1111")
check("on the bottom edge", 300, 140, 250, 220, "1100")
check("minimized, most of it below the screen", 300, 340, 250, 220, "1100")
check("at the top", 300, 0, 250, 220, "0011")
check("on the left edge", 0, 60, 250, 220, "0101")
check("on the right edge", 550, 60, 250, 220, "1010")
check("bottom right corner of the screen", 550, 140, 250, 220, "1000")
check("bottom left corner of the screen", 0, 340, 250, 220, "0100")
check("top left corner of the screen", 0, 0, 250, 220, "0001")
check("top right corner of the screen", 550, 0, 250, 220, "0010")
check("less than a pixel of rounding", 0.4, 139.6, 250, 220, "0100")
check("2 px away is not touching", 2, 138, 250, 220, "1111")

-- a side on the edge does not leave it with a small shake, only once it is edgeRelease px away
local touching = {}
local function bottomRounded(gap: number): boolean
	return windowCorners.compute({ X = 300, Y = 140 - gap }, { X = 250, Y = 220 }, SCREEN, touching).bottomLeft
end
for index, step in { { 3, true }, { 0, false }, { 3, false }, { 1, false }, { 4, false }, { 5, true }, { 3, true } } do
	assert(bottomRounded(step[1]) == step[2], `FAIL: shake on the bottom edge, step {index}`)
	passed += 1
end

print(`{passed} corner checks passed`)
