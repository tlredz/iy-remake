-- Run from the project root: lune run src/tests/commandLine_test.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local commandLine = luau.load(fs.readFile("src/ui/utils/commandLine.luau"))()
local ROW, COLUMN = 35, 21
local passed = 0

local function check(label, name, args, dashes, namesOnly)
	local gotDashes, gotNames = commandLine.fit(#name, args, COLUMN, ROW)
	assert(gotDashes == dashes and gotNames == namesOnly, `FAIL: {label} (got {gotDashes}, {gotNames})`)
	passed += 1
end

local waypoint = { { name = "waypoint", kind = "waypoint" } }
local confirm = { { name = "confirm", kind = "boolean" } }

check("no arguments: up to the column", "waypoints", {}, 10, false)
check("named like its type: written once, on the column", "tweenwaypoint", waypoint, 6, false)
check("fewer dashes keep the type", "clearwaypoints", confirm, 1, false)
check("the type goes when it can not fit", "cleargamewaypoints", confirm, 1, true)
check("spaces count, they are written as _", "chat", { { name = "your message", kind = "string" } }, 7, false)
check("nothing fits: one dash, only the names", "cleargamewaypoints", { confirm[1], confirm[1], confirm[1] }, 1, true)

print(`{passed} command line checks passed`)
