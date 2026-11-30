local Quote = require("./lib/quote.luau")

local STATE_QUOTE = "quote"
local STATE_REFRESH_REQUEST = "refresh_request"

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
		align = "start",
	}, {
		ui.label({
			text = Quote.formatPercent(percentChange),
			color = color,
		}),
		ui.label({
			text = Quote.formatDollar(dollarChange),
			color = color,
		}),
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
		}),
	}

	local price = finiteNumber(snapshot.price)
	local percentChange = finiteNumber(snapshot.percent_change)
	local dollarChange = finiteNumber(snapshot.change)

	if price ~= nil and percentChange ~= nil and dollarChange ~= nil then
		table.insert(
			fields,
			ui.column({
				gap = 2,
			}, {
				ui.label({
					text = noctalia.tr("panel.regular"),
					color = "on_surface_variant",
				}),
				ui.label({
					text = Quote.formatPrice(price),
					color = "on_surface",
				}),
				movementRow(percentChange, dollarChange),
			})
		)

		local extendedPrice = finiteNumber(snapshot.extended_price)
		local extendedPercentChange = finiteNumber(snapshot.extended_percent_change)
		local extendedDollarChange = finiteNumber(snapshot.extended_change)
		if extendedPrice ~= nil and extendedPercentChange ~= nil and extendedDollarChange ~= nil then
			table.insert(
				fields,
				ui.column({
					gap = 2,
				}, {
					ui.label({
						text = noctalia.tr("panel.after_hours"),
						color = "on_surface_variant",
					}),
					ui.label({
						text = Quote.formatPrice(extendedPrice),
						color = "on_surface",
					}),
					movementRow(extendedPercentChange, extendedDollarChange),
				})
			)
		end
	else
		table.insert(
			fields,
			ui.label({
				text = snapshot.status == "loading" and noctalia.tr("panel.loading")
					or noctalia.tr("panel.unavailable"),
				color = "error",
			})
		)
	end

	if finiteNumber(snapshot.refreshed_at) then
		table.insert(
			fields,
			ui.label({
				text = "Last refreshed: " .. noctalia.formatTime(noctalia.timeFormat(), snapshot.refreshed_at),
				color = "on_surface_variant",
			})
		)
	end

	if type(snapshot.error) == "string" and snapshot.error ~= "" then
		table.insert(
			fields,
			ui.label({
				text = snapshot.error,
				color = "error",
			})
		)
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
		gap = 8,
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
