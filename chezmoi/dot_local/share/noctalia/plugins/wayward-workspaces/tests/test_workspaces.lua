local Workspaces = dofile("lib/workspaces.luau")

local sample = {
	{
		id = 1,
		idx = 1,
		name = "Web",
		output = "eDP-1",
		is_active = false,
		is_urgent = false,
		active_window_id = 10,
	},
	{
		id = 2,
		idx = 2,
		name = nil,
		output = "eDP-1",
		is_active = true,
		is_urgent = false,
		active_window_id = nil,
	},
	{
		id = 3,
		idx = 1,
		name = "Chat",
		output = "DP-1",
		is_active = false,
		is_urgent = true,
		active_window_id = nil,
	},
	{
		id = 4,
		idx = 2,
		name = nil,
		output = "DP-1",
		is_active = false,
		is_urgent = false,
		active_window_id = nil,
	},
}

assert(Workspaces.formatLabel(sample[1], "%L") == "Web")
assert(Workspaces.formatLabel(sample[2], "%L") == "2")
assert(Workspaces.formatLabel(sample[1], "%I:%T") == "1:Web")
assert(Workspaces.formatLabel(sample[1], "%% %Q %") == "% %Q %")
assert(Workspaces.reference(sample[1]) == "Web")
assert(Workspaces.reference(sample[2]) == "2")
assert(Workspaces.isEmpty(sample[2]) == false)

local localWorkspaces = Workspaces.visible(sample, "eDP-1", false, false)
assert(#localWorkspaces == 2)
assert(localWorkspaces[1].id == 1)
assert(localWorkspaces[2].id == 2)

local nonEmpty = Workspaces.visible(sample, nil, true, true)
assert(#nonEmpty == 3)

local umbriel = Workspaces.fromUmbriel({
	id = "ws-2",
	index = 1,
	name = "Web",
	named = true,
	output = "eDP-1",
	active = true,
	focused = true,
	urgent = false,
	occupied = true,
	focused_window = "abc",
})
assert(umbriel.id == "ws-2" and umbriel.idx == 1 and umbriel.name == "Web")
assert(umbriel.is_active == true and umbriel.is_focused == true and umbriel.is_urgent == false)
assert(umbriel.active_window_id == "abc")

local unnamed = Workspaces.fromUmbriel({
	id = "ws-1",
	index = 7,
	name = "7",
	named = false,
	output = "eDP-1",
	occupied = false,
	focused_window = "",
})
assert(unnamed.name == nil and unnamed.active_window_id == nil and unnamed.is_active == false)

assert(Workspaces.neighbor(sample, "eDP-1", -1).id == 1)
assert(Workspaces.neighbor(sample, "eDP-1", 1) == nil)
assert(Workspaces.neighbor(sample, "DP-1", 1) == nil)

print("workspace tests passed")
