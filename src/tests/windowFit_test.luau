-- Run from the project root: lune run src/tests/windowFit_test.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local windowFit = luau.load(fs.readFile("src/ui/utils/windowFit.luau"), {
	injectGlobals = true,
	environment = { require = function() return {} end },
})()

local passed = 0

local function check(name, args, start, size)
	local gotStart, gotSize = windowFit.axis(table.unpack(args, 1, 5))
	assert(gotStart == start and gotSize == size, `FAIL: {name} (expected {start}, {size}, got {gotStart}, {gotSize})`)
	passed += 1
end

-- size, wanted, screen, margin, can shrink
check("fits: keeps its place", { 240, 100, 400, 8, true }, 100, 240)
check("crosses the bottom: moves up", { 240, 100, 300, 8, true }, 52, 240)
check("taller than the screen: shrinks", { 348, nil, 221, 5, true }, 5, 211)
check("in the middle", { 250, nil, 500, 8, true }, 125, 250)
check("no room for the margins: in the middle", { 213, 100, 221, 5, false }, 4, 213)
check("too tall and can not shrink: its top bar stays on the screen", { 260, 100, 221, 5, false }, 0, 260)

print(`{passed} window fit checks passed`)
