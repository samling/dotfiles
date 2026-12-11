local Quote = dofile("lib/quote.luau")

local function assertEqual(actual, expected)
	assert(actual == expected, string.format("expected %s, got %s", tostring(expected), tostring(actual)))
end

local translations = {
	["panel.regular"] = "Regular",
	["panel.after_hours"] = "After hours",
	["panel.unavailable"] = "Quote unavailable",
	["panel.loading"] = "Loading",
	["panel.previous_close"] = "Prev close",
	["menu.refresh"] = "Refresh",
}

local state = {}
local publications = {}
local rendered = nil
local closed = 0

local function node(kind)
	return function(props, children)
		return { kind = kind, props = props, children = children or {} }
	end
end

local function findText(tree, text)
	if tree.props ~= nil and tree.props.text == text then
		return tree
	end
	for _, child in ipairs(tree.children or {}) do
		local found = findText(child, text)
		if found ~= nil then
			return found
		end
	end
	return nil
end

local function loadPanel()
	local environment = setmetatable({
		require = function(module)
			assertEqual(module, "./lib/quote.luau")
			return Quote
		end,
		noctalia = {
			tr = function(key)
				return translations[key] or key
			end,
			state = {
				get = function(key)
					return state[key]
				end,
				set = function(key, value)
					state[key] = value
					table.insert(publications, { key = key, value = value })
				end,
			},
			formatTime = function()
				return "12:00"
			end,
			timeFormat = function()
				return "24h"
			end,
		},
		panel = {
			render = function(tree)
				rendered = tree
			end,
			close = function()
				closed = closed + 1
			end,
		},
		ui = {
			column = node("column"),
			row = node("row"),
			label = node("label"),
			separator = node("separator"),
			button = node("button"),
			graph = node("graph"),
		},
	}, { __index = _G })

	local chunk, loadError = loadfile("panel.luau", "t", environment)
	assert(chunk ~= nil, loadError)
	chunk()
	return environment
end

state.quote = {
	status = "ready",
	symbol = "NVDA",
	price = 119.43,
	percent_change = 2.41,
	change = 2.81,
	extended_price = 120.05,
	extended_change = 0.62,
	extended_percent_change = 0.52,
	refreshed_at = 1700000000,
}

local callbacks = loadPanel()
callbacks.onOpen()
assertEqual(#publications, 0)
assertEqual(closed, 0)
assertEqual(rendered.kind, "column")

local symbol = assert(findText(rendered, "NVDA"))
local regular = assert(findText(rendered, "Regular"))
local price = assert(findText(rendered, "$119.43"))
local afterHoursPrice = assert(findText(rendered, "$120.05"))
assert(price.props.fontSize > symbol.props.fontSize)
assert(price.props.fontSize > afterHoursPrice.props.fontSize)
assertEqual(price.props.fontWeight, "bold")
assertEqual(regular.props.color, "on_surface_variant")
assert(findText(rendered, "+$2.81 (+2.41%)"))
assert(findText(rendered, "After hours"))
assert(findText(rendered, "+$0.62 (+0.52%)"))

local afterHours = rendered.children[3]
assertEqual(rendered.children[2].kind, "separator")
assertEqual(afterHours.kind, "row")
assert(findText(afterHours, "After hours"))
assert(findText(afterHours, "$120.05"))

local footer = rendered.children[#rendered.children]
assertEqual(footer.kind, "row")
assert(findText(footer, "Last refreshed: 12:00"))
local button = assert(findText(footer, "Refresh"))
assertEqual(button.kind, "button")
assertEqual(button.props.glyph, "refresh")
assertEqual(button.props.onClick, "onRefresh")

callbacks[button.props.onClick]()
assertEqual(#publications, 1)
assertEqual(publications[1].key, "refresh_request")
assertEqual(publications[1].value, 1)
assertEqual(closed, 1)

-- Without extended data, the after-hours section and separator are omitted.
state.quote = {
	status = "ready",
	symbol = "NVDA",
	price = 119.43,
	percent_change = 2.41,
	change = 2.81,
}
rendered = nil
callbacks.onOpen()
assertEqual(findText(rendered, "After hours") == nil, true)
assert(findText(rendered, "+$2.81 (+2.41%)"))
for _, child in ipairs(rendered.children) do
	assertEqual(child.kind == "separator", false)
end

-- A quote that has never been fetched still renders a usable Refresh button.
state.quote = { status = "loading", symbol = "NVDA" }
rendered = nil
callbacks.onOpen()
assertEqual(findText(rendered, "Loading") ~= nil, true)
assertEqual(assert(findText(rendered, "Refresh")).kind, "button")

state.quote = {
	status = "stale",
	symbol = "NVDA",
	price = 119.43,
	percent_change = 2.41,
	change = 2.81,
	error = "Network request failed",
}
rendered = nil
callbacks.onOpen()
assertEqual(findText(rendered, "Network request failed") ~= nil, true)
assert(findText(rendered, "+$2.81 (+2.41%)"))

-- Reopening does not fetch until clicked; each click publishes a new value.
callbacks.onOpen()
assertEqual(#publications, 1)
callbacks.onRefresh()
assertEqual(publications[2].value, 2)
assertEqual(closed, 2)

-- A fresh panel VM must not reuse the previous request value.
callbacks = loadPanel()
callbacks.onOpen()
assertEqual(#publications, 2)
callbacks.onRefresh()
assertEqual(publications[3].value, 3)
assertEqual(closed, 3)

-- The intraday chart sits under the regular-session block when a matching series exists.
local function findKind(tree, kind)
	if tree.kind == kind then
		return tree
	end
	for _, child in ipairs(tree.children or {}) do
		local found = findKind(child, kind)
		if found ~= nil then
			return found
		end
	end
	return nil
end

state.quote = {
	status = "ready",
	symbol = "NVDA",
	price = 119.43,
	percent_change = -2.41,
	change = -2.81,
	extended_price = 120.05,
	extended_change = 0.62,
	extended_percent_change = 0.52,
}
state.series = {
	symbol = "NVDA",
	closes = { 122.24, 121, 119.43 },
	start_time = "9:30",
	end_time = "9:40",
	timezone = "ET",
}
rendered = nil
callbacks.onOpen()
local graph = assert(findKind(rendered, "graph"))
assert(findKind(rendered.children[2], "graph") == graph, "chart must follow the regular-session block")
assertEqual(rendered.children[3].kind, "separator")
assert(findText(rendered.children[2], "9:30"))
assert(findText(rendered.children[2], "9:40 ET"))
assert(findText(rendered.children[2], "Prev close $122.24"))
assert(findText(rendered.children[2], "$122.24"))
assert(findText(rendered.children[2], "$119.43"))
assertEqual(#graph.props.values, 3)
assertEqual(#graph.props.values2, 3)
assertEqual(graph.props.color, "error")
assert(graph.props.height > 0)
for index, value in ipairs(graph.props.values) do
	assert(value >= 0 and value <= 1)
	assertEqual(graph.props.values2[index], graph.props.values2[1])
end

state.series = { symbol = "AMD", closes = { 1, 2 } }
rendered = nil
callbacks.onOpen()
assertEqual(findKind(rendered, "graph"), nil)

state.series = { symbol = "NVDA", closes = {} }
rendered = nil
callbacks.onOpen()
assertEqual(findKind(rendered, "graph"), nil)

print("panel tests passed")
