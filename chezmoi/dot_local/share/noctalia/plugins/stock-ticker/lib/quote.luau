local M = {}

local QUOTE_URL = "https://api.twelvedata.com/quote"
local SERIES_URL = "https://api.twelvedata.com/time_series"
local SERIES_INTERVAL = "5min"
-- 6.5 regular-session hours at 5-minute bars.
local SERIES_OUTPUT_SIZE = 78
local CHART_PADDING = 0.08
local TIMEZONE_ABBREVIATIONS = {
	["America/New_York"] = "ET",
	["America/Chicago"] = "CT",
}
local YAHOO_URL = "https://finance.yahoo.com/quote/"

local function percentEncode(value)
	return (
		string.gsub(value, ".", function(character)
			local byte = string.byte(character)
			local allowed = (byte >= 48 and byte <= 57)
				or (byte >= 65 and byte <= 90)
				or (byte >= 97 and byte <= 122)
				or character == "-"
				or character == "."
				or character == "_"
				or character == "~"

			if allowed then
				return character
			end

			return string.format("%%%02X", byte)
		end)
	)
end

local function messageFrom(payload)
	if type(payload) ~= "table" or type(payload.message) ~= "string" then
		return ""
	end

	return string.lower(payload.message)
end

local function finiteNumber(value)
	if type(value) ~= "number" and type(value) ~= "string" then
		return nil
	end

	local number = tonumber(value)
	if number == nil or number ~= number or number == math.huge or number == -math.huge then
		return nil
	end

	return number
end

function M.trim(value)
	if type(value) ~= "string" then
		return ""
	end

	return (string.gsub(value, "^%s*(.-)%s*$", "%1"))
end

function M.normalizeSymbol(value)
	return string.upper(M.trim(value))
end

function M.requestUrl(symbol, apiKey, includeExtended)
	local normalizedSymbol = M.normalizeSymbol(symbol)
	local normalizedKey = M.trim(apiKey)
	if normalizedSymbol == "" or normalizedKey == "" then
		return nil
	end

	local url = QUOTE_URL .. "?symbol=" .. percentEncode(normalizedSymbol) .. "&apikey=" .. percentEncode(normalizedKey)
	if includeExtended ~= false then
		url = url .. "&prepost=true"
	end

	return url
end

function M.seriesUrl(symbol, apiKey)
	local normalizedSymbol = M.normalizeSymbol(symbol)
	local normalizedKey = M.trim(apiKey)
	if normalizedSymbol == "" or normalizedKey == "" then
		return nil
	end

	return SERIES_URL
		.. "?symbol="
		.. percentEncode(normalizedSymbol)
		.. "&interval="
		.. SERIES_INTERVAL
		.. "&outputsize="
		.. SERIES_OUTPUT_SIZE
		.. "&apikey="
		.. percentEncode(normalizedKey)
end

function M.errorMessage(httpStatus, payload)
	local message = messageFrom(payload)
	local authenticationError = httpStatus == 401
		or httpStatus == 403
		or string.find(message, "api key", 1, true) ~= nil
		or string.find(message, "auth", 1, true) ~= nil
	if authenticationError then
		return "Authentication failed"
	end

	local rateLimitError = httpStatus == 429
		or string.find(message, "rate limit", 1, true) ~= nil
		or string.find(message, "too many requests", 1, true) ~= nil
	if rateLimitError then
		return "Rate limit reached"
	end

	local plainMessage = string.gsub(message, "%*", "")
	local invalidSymbol = string.find(plainMessage, "invalid symbol", 1, true) ~= nil
		or string.find(plainMessage, "symbol not found", 1, true) ~= nil
		or string.find(plainMessage, "symbol parameter is missing or invalid", 1, true) ~= nil
		or string.find(plainMessage, "symbol or figi parameter is missing or invalid", 1, true) ~= nil
	if invalidSymbol then
		return "Invalid symbol"
	end

	if httpStatus == 0 then
		return "Network request failed"
	end

	if type(httpStatus) == "number" and (httpStatus < 200 or httpStatus >= 300) then
		return string.format("Quote request failed (HTTP %d)", httpStatus)
	end

	if type(payload) == "table" and string.lower(tostring(payload.status or "")) == "error" then
		return "Provider rejected the request"
	end

	return nil
end

function M.extendedQuotesUnsupported(httpStatus, payload)
	local code = type(payload) == "table" and tonumber(payload.code) or nil
	if httpStatus == 403 or code == 403 then
		return true
	end

	local message = messageFrom(payload)
	return string.find(message, "prepost", 1, true) ~= nil
		or string.find(message, "pre/post", 1, true) ~= nil
		or string.find(message, "extended", 1, true) ~= nil
		or string.find(message, "upgrade required", 1, true) ~= nil
end

function M.parse(payload, expectedSymbol)
	if type(payload) ~= "table" then
		return nil, "Malformed quote response"
	end

	local providerError = M.errorMessage(200, payload)
	if providerError ~= nil then
		return nil, providerError
	end

	local symbol = M.normalizeSymbol(payload.symbol)
	if symbol == "" then
		return nil, "Malformed quote response"
	end

	local expected = M.normalizeSymbol(expectedSymbol)
	if expected ~= "" and symbol ~= expected then
		return nil, "Quote response did not match " .. expected
	end

	local price = finiteNumber(payload.close)
	local percentChange = finiteNumber(payload.percent_change)
	if price == nil or percentChange == nil then
		return nil, "Malformed quote response"
	end

	local previousClose = finiteNumber(payload.previous_close)
	local change = finiteNumber(payload.change)
	if change == nil and previousClose ~= nil then
		change = price - previousClose
	end
	if change == nil and percentChange ~= -100 then
		change = price - (price * 100 / (100 + percentChange))
	end

	local extendedPrice = finiteNumber(payload.extended_price)
	local extendedChange = finiteNumber(payload.extended_change)
	local extendedPercentChange = finiteNumber(payload.extended_percent_change)
	local extendedTimestamp = finiteNumber(payload.extended_timestamp)

	return {
		symbol = symbol,
		price = price,
		percent_change = percentChange,
		change = change,
		extended_price = extendedPrice,
		extended_change = extendedChange,
		extended_percent_change = extendedPercentChange,
		extended_timestamp = extendedTimestamp,
		is_market_open = payload.is_market_open == true,
	}
end

-- "2026-12-09 09:30:00" -> "9:30", in the exchange's local time.
local function clockTime(datetime)
	if type(datetime) ~= "string" then
		return nil
	end
	local hour, minute = string.match(datetime, "^%d%d%d%d%-%d%d%-%d%d[ T](%d%d):(%d%d)")
	if hour == nil then
		return nil
	end
	return tostring(tonumber(hour)) .. ":" .. minute
end

-- Returns the closes of the newest trading day in the payload, oldest first.
function M.parseSeries(payload, expectedSymbol)
	if type(payload) ~= "table" then
		return nil, "Malformed series response"
	end

	local providerError = M.errorMessage(200, payload)
	if providerError ~= nil then
		return nil, providerError
	end

	local meta = type(payload.meta) == "table" and payload.meta or {}
	local symbol = M.normalizeSymbol(meta.symbol)
	local expected = M.normalizeSymbol(expectedSymbol)
	if expected ~= "" and symbol ~= "" and symbol ~= expected then
		return nil, "Series response did not match " .. expected
	end
	if type(payload.values) ~= "table" then
		return nil, "Malformed series response"
	end

	local bars = {}
	for _, bar in ipairs(payload.values) do
		local close = type(bar) == "table" and finiteNumber(bar.close) or nil
		local datetime = type(bar) == "table" and bar.datetime or nil
		if close ~= nil and type(datetime) == "string" and #datetime >= 10 then
			table.insert(bars, { datetime = datetime, close = close })
		end
	end
	if #bars == 0 then
		return nil, "Empty series response"
	end

	table.sort(bars, function(left, right)
		return left.datetime < right.datetime
	end)

	local date = string.sub(bars[#bars].datetime, 1, 10)
	local closes = {}
	local startDatetime = nil
	for _, bar in ipairs(bars) do
		if string.sub(bar.datetime, 1, 10) == date then
			startDatetime = startDatetime or bar.datetime
			table.insert(closes, bar.close)
		end
	end

	return {
		symbol = expected ~= "" and expected or symbol,
		date = date,
		closes = closes,
		start_time = clockTime(startDatetime),
		end_time = clockTime(bars[#bars].datetime),
		timezone = TIMEZONE_ABBREVIATIONS[meta.exchange_timezone],
	}
end

-- Scales closes and the previous-close line into the 0-1 range ui.graph expects.
-- low and high are the prices at the bottom and top of the plotted range, before padding.
function M.chartValues(closes, previousClose)
	if type(closes) ~= "table" or #closes == 0 then
		return nil
	end

	local low = previousClose or closes[1]
	local high = low
	for _, close in ipairs(closes) do
		low = math.min(low, close)
		high = math.max(high, close)
	end

	local span = high - low
	local function scale(value)
		if span <= 0 then
			return 0.5
		end
		return CHART_PADDING + (value - low) / span * (1 - 2 * CHART_PADDING)
	end

	local values = {}
	local reference = {}
	local referenceValue = previousClose ~= nil and scale(previousClose) or nil
	for index, close in ipairs(closes) do
		values[index] = scale(close)
		reference[index] = referenceValue
	end

	-- ui.graph needs at least two points to draw a line.
	if #values == 1 then
		values[2] = values[1]
		reference[2] = referenceValue
	end

	return {
		values = values,
		reference = referenceValue ~= nil and reference or nil,
		low = low,
		high = high,
	}
end

function M.formatPrice(value)
	return string.format("$%.2f", value)
end

function M.formatPercent(value)
	if value == 0 then
		value = 0
	end

	return string.format("%+.2f%%", value)
end

function M.formatDollar(value)
	if value == 0 then
		value = 0
	end

	if value >= 0 then
		return "+$" .. string.format("%.2f", value)
	end

	return "-$" .. string.format("%.2f", -value)
end

function M.movement(value)
	if value > 0 then
		return "gain"
	elseif value < 0 then
		return "loss"
	end

	return "neutral"
end

function M.yahooUrl(symbol)
	local normalizedSymbol = M.normalizeSymbol(symbol)
	if normalizedSymbol == "" then
		return nil
	end

	return YAHOO_URL .. percentEncode(normalizedSymbol)
end

return M
