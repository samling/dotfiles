local Quote = require("./lib/quote.luau")

local STATE_QUOTE = "quote"
local STATE_REFRESH_REQUEST = "refresh_request"

local HEADER_FONT_SIZE = 15
local PRICE_FONT_SIZE = 20
local SECTION_FONT_SIZE = 10
local FOOTER_FONT_SIZE = 9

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

local function movementRow(percentChange, dollarChange)
	local color = movementColor(percentChange)
	return ui.row({
		gap = 8,
		align = "start",
	}, {
		ui.label({
			text = Quote.formatPercent(percentChange),
			color = color,
			fontSize = FOOTER_FONT_SIZE + 1,
		}),
		ui.label({
			text = Quote.formatDollar(dollarChange),
			color = color,
			fontSize = FOOTER_FONT_SIZE + 1,
		}),
	})
end

local function quoteSection(title, price, percentChange, dollarChange)
	return ui.column({
		gap = 1,
		align = "start",
	}, {
		ui.label({
			text = title,
			color = "on_surface_variant",
			fontSize = SECTION_FONT_SIZE,
			fontWeight = "medium",
		}),
		ui.label({
			text = Quote.formatPrice(price),
			color = "on_surface",
			fontSize = PRICE_FONT_SIZE,
			fontWeight = "bold",
		}),
		movementRow(percentChange, dollarChange),
	})
end

local function footer(text, color)
	return ui.label({
		text = text,
		color = color,
		fontSize = FOOTER_FONT_SIZE,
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

	local fields = {
		ui.label({
			text = symbol,
			fontSize = HEADER_FONT_SIZE,
			fontWeight = "bold",
		}),
	}

	local price = finiteNumber(snapshot.price)
	local percentChange = finiteNumber(snapshot.percent_change)
	local dollarChange = finiteNumber(snapshot.change)

	if price ~= nil and percentChange ~= nil and dollarChange ~= nil then
		table.insert(fields, quoteSection(noctalia.tr("panel.regular"), price, percentChange, dollarChange))

		local extendedPrice = finiteNumber(snapshot.extended_price)
		local extendedPercentChange = finiteNumber(snapshot.extended_percent_change)
		local extendedDollarChange = finiteNumber(snapshot.extended_change)
		if extendedPrice ~= nil and extendedPercentChange ~= nil and extendedDollarChange ~= nil then
			table.insert(fields, ui.separator({}))
			table.insert(
				fields,
				quoteSection(
					noctalia.tr("panel.after_hours"),
					extendedPrice,
					extendedPercentChange,
					extendedDollarChange
				)
			)
		end
	else
		table.insert(
			fields,
			footer(
				snapshot.status == "loading" and noctalia.tr("panel.loading") or noctalia.tr("panel.unavailable"),
				"error"
			)
		)
	end

	if finiteNumber(snapshot.refreshed_at) then
		table.insert(
			fields,
			footer(
				"Last refreshed: " .. noctalia.formatTime(noctalia.timeFormat(), snapshot.refreshed_at),
				"on_surface_variant"
			)
		)
	end

	if type(snapshot.error) == "string" and snapshot.error ~= "" then
		table.insert(fields, footer(snapshot.error, "error"))
	end

	table.insert(
		fields,
		ui.button({
			text = noctalia.tr("menu.refresh"),
			glyph = "refresh",
			variant = "ghost",
			contentAlign = "start",
			onClick = "onRefresh",
		})
	)

	panel.render(ui.column({
		gap = 6,
	}, fields))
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
