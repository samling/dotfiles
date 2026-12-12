local originalRequire = require

function require(path)
	if path == "./lib/workspaces.luau" then
		return dofile("lib/workspaces.luau")
	end
	return originalRequire(path)
end

local state = {}
local subscribeOptions = nil
local onEvent = nil
local compositorName = "niri"
local subscriptionId = 1

noctalia = {
	log = function() end,
	compositor = {
		name = function()
			return compositorName
		end,
		subscribe = function(options, callback)
			subscribeOptions = options
			onEvent = callback
			return subscriptionId
		end,
	},
	state = {
		set = function(key, value)
			state[key] = value
		end,
	},
}

dofile("service.luau")

assert(state.status == "connecting")
assert(subscribeOptions.events[1] == "workspaces")

-- niri
onEvent("WorkspacesChanged", {
	workspaces = {
		{ id = 2, idx = 2, output = "eDP-1", is_active = false, is_focused = false },
		{ id = 1, idx = 1, output = "eDP-1", is_active = true, is_focused = true },
	},
})
assert(state.status == "ready")
assert(state.workspaces[1].id == 1)

onEvent("WorkspaceActivated", { id = 2, focused = true })
assert(state.workspaces[1].is_active == false)
assert(state.workspaces[1].is_focused == false)
assert(state.workspaces[2].is_active == true)
assert(state.workspaces[2].is_focused == true)

onEvent("reset", nil)
assert(state.status == "connecting")
assert(#state.workspaces == 0)

-- Umbriel
onEvent("workspaces", {
	{ id = "ws-3", index = 2, name = "Terminal", named = true, output = "eDP-1", active = true, occupied = true, focused_window = "x" },
	{ id = "ws-2", index = 1, name = "Web", named = true, output = "eDP-1", active = false, occupied = true, focused_window = "y" },
})
assert(state.status == "ready")
assert(state.workspaces[1].name == "Web")
assert(state.workspaces[2].is_active == true)

onEvent("error", "unknown event family")
assert(state.status == "ready")

-- unsupported compositor
compositorName = "sway"
subscriptionId = nil
dofile("service.luau")
assert(state.status == "unavailable")

print("service tests passed")
