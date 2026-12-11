local Quote = require("./lib/quote.luau")

local STATE_QUOTE = "quote"
local STATE_REFRESH_REQUEST = "refresh_request"
local STATE_SERIES = "series"
local CHART_HEIGHT = 72
local CHART_FILL_OPACITY = 0.25
local REFERENCE_LINE_COLOR = "on_surface_variant/0.5"
local AXIS_FONT_SIZE = 9

local PRICE_FONT_SIZE = 30
local SECONDARY_PRICE_FONT_SIZE = 15
local MUTED_COLOR = "on_surface_variant"

local function finiteNumber(value)
	if type(value) ~= "number" then
		return nil
	end
	if value ~= value or value == math.huge or value == -math.huge then
		return nil
	end
	return value
end

local function movementColor(value)
	if value > 0 then
		return "#4CAF50"
	elseif value < 0 then
		return "error"
	end

	return "on_surface_variant"
end

local function movementLabel(percentChange, dollarChange, fontSize, textAlign)
	return ui.label({
		text = Quote.formatDollar(dollarChange) .. " (" .. Quote.formatPercent(percentChange) .. ")",
		color = movementColor(percentChange),
		fontSize = fontSize,
		fontWeight = "medium",
		textAlign = textAlign,
	})
end

local function secondaryLabel(text, color)
	return ui.label({ text = text, color = color or MUTED_COLOR, fontSize = 11 })
end

local function axisLabel(text)
	return ui.label({ text = text, color = MUTED_COLOR, fontSize = AXIS_FONT_SIZE })
end

local function splitRow(left, right)
	return ui.row({ gap = 8, align = "center", justify = "space_between" }, { left, right })
end

local function afterHoursRow(price, percentChange, dollarChange)
	return splitRow(
		secondaryLabel(noctalia.tr("panel.after_hours")),
		ui.column({ gap = 2 }, {
			ui.label({
				text = Quote.formatPrice(price),
				fontSize = SECONDARY_PRICE_FONT_SIZE,
				fontWeight = "medium",
				textAlign = "end",
			}),
			movementLabel(percentChange, dollarChange, 11, "end"),
		})
	)
end

local function intradayChart(symbol, price, percentChange, dollarChange)
	local series = noctalia.state.get(STATE_SERIES)
	if type(series) ~= "table" or Quote.normalizeSymbol(series.symbol) ~= symbol then
		return nil
	end

	local previousClose = price - dollarChange
	local chart = Quote.chartValues(series.closes, previousClose)
	if chart == nil then
		return nil
	end

	local graph = ui.graph({
		values = chart.values,
		values2 = chart.reference,
		color = movementColor(percentChange),
		color2 = REFERENCE_LINE_COLOR,
		lineWidth = 2,
		fillOpacity = CHART_FILL_OPACITY,
		height = CHART_HEIGHT,
	})

	local endTime = series.end_time or ""
	if series.timezone ~= nil and endTime ~= "" then
		endTime = endTime .. " " .. series.timezone
	end
	local timeAxis = ui.row({ gap = 4, align = "center", justify = "space_between" }, {
		axisLabel(series.start_time or ""),
		axisLabel(noctalia.tr("panel.previous_close") .. " " .. Quote.formatPrice(previousClose)),
		axisLabel(endTime),
	})

	-- The top and bottom labels line up with the padded edges of the plotted range.
	local priceAxis = ui.column({ height = CHART_HEIGHT, justify = "space_between" }, {
		axisLabel(Quote.formatPrice(chart.high)),
		axisLabel(Quote.formatPrice(chart.low)),
	})

	return ui.row({ gap = 6, align = "start" }, {
		ui.column({ gap = 2, flexGrow = 1 }, { graph, timeAxis }),
		priceAxis,
	})
end

local function render()
	local snapshot = noctalia.state.get(STATE_QUOTE)
	if type(snapshot) ~= "table" or next(snapshot) == nil then
		snapshot = {
			status = "loading",
			symbol = "Stock Ticker",
		}
	end

	local symbol = Quote.normalizeSymbol(snapshot.symbol)
	if symbol == "" then
		symbol = "Stock Ticker"
	end

	local symbolLabel = ui.label({ text = symbol, fontSize = 16, fontWeight = "bold" })
	local price = finiteNumber(snapshot.price)
	local percentChange = finiteNumber(snapshot.percent_change)
	local dollarChange = finiteNumber(snapshot.change)
	local fields = {}

	if price ~= nil and percentChange ~= nil and dollarChange ~= nil then
		fields[1] = ui.column({ gap = 3 }, {
			splitRow(symbolLabel, secondaryLabel(noctalia.tr("panel.regular"))),
			ui.label({ text = Quote.formatPrice(price), fontSize = PRICE_FONT_SIZE, fontWeight = "bold" }),
			movementLabel(percentChange, dollarChange, 13, "start"),
		})

		local chart = intradayChart(symbol, price, percentChange, dollarChange)
		if chart ~= nil then
			table.insert(fields, chart)
		end

		local extendedPrice = finiteNumber(snapshot.extended_price)
		local extendedPercentChange = finiteNumber(snapshot.extended_percent_change)
		local extendedDollarChange = finiteNumber(snapshot.extended_change)
		if extendedPrice ~= nil and extendedPercentChange ~= nil and extendedDollarChange ~= nil then
			table.insert(fields, ui.separator({ thickness = 1 }))
			table.insert(fields, afterHoursRow(extendedPrice, extendedPercentChange, extendedDollarChange))
		end
	else
		local loading = snapshot.status == "loading"
		fields[1] = symbolLabel
		fields[2] = secondaryLabel(
			loading and noctalia.tr("panel.loading") or noctalia.tr("panel.unavailable"),
			loading and MUTED_COLOR or "error"
		)
	end

	if type(snapshot.error) == "string" and snapshot.error ~= "" then
		table.insert(fields, secondaryLabel(snapshot.error, "error"))
	end

	local refresh = ui.button({
		text = noctalia.tr("menu.refresh"),
		glyph = "refresh",
		variant = "ghost",
		controlSize = "sm",
		fontSize = 11,
		onClick = "onRefresh",
	})
	local refreshedAt = finiteNumber(snapshot.refreshed_at)
	if refreshedAt ~= nil then
		table.insert(
			fields,
			splitRow(
				secondaryLabel("Last refreshed: " .. noctalia.formatTime(noctalia.timeFormat(), refreshedAt)),
				refresh
			)
		)
	else
		table.insert(fields, ui.row({ justify = "end" }, { refresh }))
	end

	panel.render(ui.column({ gap = 8, padding = 8 }, fields))
end

function onOpen()
	render()
end

function onRefresh()
	-- Change the value on every click, including after this panel is reloaded.
	local request = noctalia.state.get(STATE_REFRESH_REQUEST) or 0
	noctalia.state.set(STATE_REFRESH_REQUEST, request + 1)
	panel.close()
end

onOpen()
