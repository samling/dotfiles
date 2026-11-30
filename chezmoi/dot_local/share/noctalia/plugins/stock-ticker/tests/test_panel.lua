local Quote = dofile("lib/quote.luau")

local function assertEqual(actual, expected)
	assert(actual == expected, string.format("expected %s, got %s", tostring(expected), tostring(actual)))
end

local translations = {
	["panel.regular"] = "Regular",
	["panel.after_hours"] = "After hours",
	["panel.unavailable"] = "Quote unavailable",
	["panel.loading"] = "Loading",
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
assertEqual(rendered.props.gap, 6)

assertEqual(rendered.children[1].kind, "label")
assertEqual(rendered.children[1].props.text, "NVDA")
assertEqual(rendered.children[1].props.fontSize, 15)
assertEqual(rendered.children[1].props.fontWeight, "bold")

local regular = findText(rendered, "Regular")
assertEqual(regular ~= nil, true)
assertEqual(regular.props.fontSize, 10)
assertEqual(regular.props.fontWeight, "medium")
local price = findText(rendered, "$119.43")
assertEqual(price ~= nil, true)
assertEqual(price.props.fontSize, 20)
assertEqual(price.props.fontWeight, "bold")
assertEqual(findText(rendered, "+2.41%") ~= nil, true)
assertEqual(findText(rendered, "+$2.81") ~= nil, true)

assertEqual(findText(rendered, "After hours") ~= nil, true)
assertEqual(findText(rendered, "$120.05") ~= nil, true)
assertEqual(findText(rendered, "+0.52%") ~= nil, true)
assertEqual(findText(rendered, "+$0.62") ~= nil, true)

local separator = nil
for _, child in ipairs(rendered.children) do
	if child.kind == "separator" then
		separator = child
		break
	end
end
assertEqual(separator ~= nil, true)
assertEqual(findText(rendered, "Last refreshed: 12:00") ~= nil, true)

local button = rendered.children[#rendered.children]
assertEqual(button.kind, "button")
assertEqual(button.props.text, "Refresh")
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
assertEqual(findText(rendered, "+$2.81") ~= nil, true)
for _, child in ipairs(rendered.children) do
	assertEqual(child.kind == "separator", false)
end

-- A quote that has never been fetched still renders a usable Refresh button.
state.quote = { status = "loading", symbol = "NVDA" }
rendered = nil
callbacks.onOpen()
assertEqual(findText(rendered, "Loading") ~= nil, true)
assertEqual(rendered.children[#rendered.children].kind, "button")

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
assertEqual(findText(rendered, "+$2.81") ~= nil, true)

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

print("panel tests passed")
