local M = {}

local function workspaceTitle(workspace)
	if type(workspace.name) == "string" and workspace.name ~= "" then
		return workspace.name
	end

	return ""
end

function M.formatLabel(workspace, format)
	local index = tostring(workspace.idx or "")
	local title = workspaceTitle(workspace)
	local label = title ~= "" and title or index
	local output = {}
	local cursor = 1

	while cursor <= #format do
		local current = string.sub(format, cursor, cursor)
		if current ~= "%" or cursor == #format then
			table.insert(output, current)
			cursor = cursor + 1
		else
			local token = string.sub(format, cursor + 1, cursor + 1)
			if token == "I" then
				table.insert(output, index)
			elseif token == "T" then
				table.insert(output, title)
			elseif token == "L" then
				table.insert(output, label)
			elseif token == "%" then
				table.insert(output, "%")
			else
				table.insert(output, "%" .. token)
			end
			cursor = cursor + 2
		end
	end

	return table.concat(output)
end

function M.isEmpty(workspace)
	return workspace.active_window_id == nil and workspace.is_active ~= true and workspace.is_urgent ~= true
end

function M.visible(workspaces, outputName, showAllOutputs, hideEmpty)
	local visible = {}
	if type(workspaces) ~= "table" then
		return visible
	end

	for _, workspace in ipairs(workspaces) do
		local onOutput = showAllOutputs or outputName == nil or workspace.output == outputName
		if onOutput and (not hideEmpty or not M.isEmpty(workspace)) then
			table.insert(visible, workspace)
		end
	end

	return visible
end

-- Maps an Umbriel workspace entry onto the niri field names the widget uses.
function M.fromUmbriel(workspace)
	local focusedWindow = workspace.focused_window
	return {
		id = workspace.id,
		idx = workspace.index,
		name = workspace.named == true and workspace.name or nil,
		output = workspace.output,
		is_active = workspace.active == true,
		is_focused = workspace.focused == true,
		is_urgent = workspace.urgent == true,
		active_window_id = (workspace.occupied == true and focusedWindow ~= "") and focusedWindow or nil,
	}
end

-- Returns the workspace `steps` positions away from the active one on `outputName`, clamped to the ends.
function M.neighbor(workspaces, outputName, steps)
	local onOutput = M.visible(workspaces, outputName, false, false)
	local current = nil
	for position, workspace in ipairs(onOutput) do
		if workspace.is_active == true then
			current = position
			break
		end
	end

	if current == nil then
		return nil
	end

	local target = math.max(1, math.min(#onOutput, current + steps))
	if target == current then
		return nil
	end

	return onOutput[target]
end

function M.reference(workspace)
	local title = workspaceTitle(workspace)
	if title ~= "" then
		return title
	end

	if workspace.idx ~= nil then
		return tostring(workspace.idx)
	end

	return nil
end

return M
