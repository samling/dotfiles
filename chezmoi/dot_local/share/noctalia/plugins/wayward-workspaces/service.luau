local Workspaces = require("./lib/workspaces.luau")

local STATE_WORKSPACES = "workspaces"
local STATE_STATUS = "status"

local workspaces = {}

local function publishWorkspaces()
	noctalia.state.set(STATE_WORKSPACES, workspaces)
	noctalia.state.set(STATE_STATUS, "ready")
end

local function applyWorkspaces(list)
	workspaces = {}
	for _, workspace in ipairs(list) do
		table.insert(workspaces, workspace)
	end
	table.sort(workspaces, function(a, b)
		return (a.idx or 0) < (b.idx or 0)
	end)
	publishWorkspaces()
end

local function applyActivated(id, isFocused)
	local activated = nil
	for _, workspace in ipairs(workspaces) do
		if workspace.id == id then
			activated = workspace
			break
		end
	end

	if activated == nil then
		return
	end

	for _, workspace in ipairs(workspaces) do
		if workspace.output == activated.output then
			workspace.is_active = workspace.id == id
		end
		if isFocused then
			workspace.is_focused = workspace.id == id
		end
	end

	publishWorkspaces()
end

local function onEvent(event, data)
	if event == "reset" then
		workspaces = {}
		noctalia.state.set(STATE_WORKSPACES, workspaces)
		noctalia.state.set(STATE_STATUS, "connecting")
	elseif event == "error" then
		noctalia.log("Compositor rejected the workspace subscription: " .. tostring(data))
	elseif event == "workspaces" and type(data) == "table" then
		-- Umbriel sends a full snapshot on every change.
		local list = {}
		for _, workspace in ipairs(data) do
			table.insert(list, Workspaces.fromUmbriel(workspace))
		end
		applyWorkspaces(list)
	elseif event == "WorkspacesChanged" and type(data) == "table" and type(data.workspaces) == "table" then
		applyWorkspaces(data.workspaces)
	elseif event == "WorkspaceActivated" and type(data) == "table" then
		applyActivated(data.id, data.focused == true)
	end
end

noctalia.state.set(STATE_STATUS, "connecting")

local subscription = noctalia.compositor.subscribe({ events = { "workspaces" } }, onEvent)

if subscription == nil then
	noctalia.state.set(STATE_STATUS, "unavailable")
	noctalia.log("No workspace event stream on " .. noctalia.compositor.name())
end
