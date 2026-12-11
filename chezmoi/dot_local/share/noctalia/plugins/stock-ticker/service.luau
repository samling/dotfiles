local Quote = require("./lib/quote.luau")

local STATE_QUOTE = "quote"
local STATE_REFRESH_REQUEST = "refresh_request"
local STATE_SERIES = "series"
local SERIES_REQUEST_TIMEOUT_SECONDS = 60
local MINIMUM_SCHEDULING_INTERVAL_MS = 16
local DEFAULT_REFRESH_INTERVAL_MINUTES = 5
local MINIMUM_REFRESH_INTERVAL_MINUTES = 1
local MAXIMUM_REFRESH_INTERVAL_MINUTES = 1440
local MILLISECONDS_PER_MINUTE = 60000
local REQUEST_WATCHDOG_INTERVAL_MS = 60000

local symbol = ""
local apiKey = ""
local refreshIntervalMs = DEFAULT_REFRESH_INTERVAL_MINUTES * MILLISECONDS_PER_MINUTE
local generation = 0
local nextRequestId = 0
local activeRequestId = nil
local activeRequestGeneration = nil
local refreshPending = false
local replacementScheduled = false
local snapshot = nil
local seriesSnapshot = nil
local nextSeriesRequestId = 0
local activeSeriesRequestId = nil
local activeSeriesRequestedAt = 0
local seriesFetchedWhileOpen = false
local seriesUnsupported = false

local function publish(value)
	snapshot = value
	noctalia.state.set(STATE_QUOTE, value)
end

local function publishSeries(value)
	seriesSnapshot = value
	noctalia.state.set(STATE_SERIES, value)
end

local function finishSeriesRequest(requestId, requestGeneration, requestSymbol, marketOpen, response)
	if requestId ~= activeSeriesRequestId then
		return
	end
	activeSeriesRequestId = nil
	if requestGeneration ~= generation then
		return
	end

	local status = 0
	local payload = nil
	if type(response) == "table" then
		status = tonumber(response.status) or 0
		if type(response.body) == "string" and response.body ~= "" then
			payload = noctalia.json.decode(response.body)
		end
	end

	local requestSucceeded = type(response) == "table" and response.ok == true and status >= 200 and status < 300
	if not requestSucceeded and Quote.extendedQuotesUnsupported(status, payload) then
		seriesUnsupported = true
		noctalia.log("Stock ticker: intraday series is not available on this plan")
		return
	end

	local series, seriesError = nil, Quote.errorMessage(status, payload)
	if requestSucceeded and seriesError == nil then
		series, seriesError = Quote.parseSeries(payload, requestSymbol)
	end
	if series == nil then
		noctalia.log("Stock ticker: intraday series failed: " .. (seriesError or "Network request failed"))
		return
	end

	seriesFetchedWhileOpen = marketOpen
	publishSeries(series)
end

local function requestSeries(marketOpen)
	if seriesUnsupported then
		return
	end

	local current = seriesSnapshot ~= nil and seriesSnapshot.symbol == symbol and #seriesSnapshot.closes > 0
	-- After the close, refetch once to pick up the final bars, then hold until the next session.
	if current and not marketOpen and not seriesFetchedWhileOpen then
		return
	end
	if activeSeriesRequestId ~= nil and os.time() - activeSeriesRequestedAt < SERIES_REQUEST_TIMEOUT_SECONDS then
		return
	end

	local url = Quote.seriesUrl(symbol, apiKey)
	if url == nil then
		return
	end

	nextSeriesRequestId = nextSeriesRequestId + 1
	local requestId = nextSeriesRequestId
	local requestGeneration = generation
	local requestSymbol = symbol
	activeSeriesRequestId = requestId
	activeSeriesRequestedAt = os.time()
	local accepted = noctalia.http({
		url = url,
		headers = { "Accept: application/json" },
	}, function(response)
		finishSeriesRequest(requestId, requestGeneration, requestSymbol, marketOpen, response)
	end)
	if not accepted and activeSeriesRequestId == requestId then
		activeSeriesRequestId = nil
	end
end

local function resolveRefreshIntervalMs()
	local configuredMinutes = tonumber(noctalia.getConfig("refresh_interval_minutes"))
	if configuredMinutes == nil or configuredMinutes ~= configuredMinutes then
		configuredMinutes = DEFAULT_REFRESH_INTERVAL_MINUTES
	end

	configuredMinutes = math.floor(configuredMinutes)
	configuredMinutes = math.max(MINIMUM_REFRESH_INTERVAL_MINUTES, configuredMinutes)
	configuredMinutes = math.min(MAXIMUM_REFRESH_INTERVAL_MINUTES, configuredMinutes)
	return configuredMinutes * MILLISECONDS_PER_MINUTE
end

local function resolveConfig()
	local resolvedSymbol = Quote.normalizeSymbol(noctalia.getConfig("symbol"))
	local environmentKey = Quote.trim(noctalia.getenv("TWELVE_DATA_API_KEY"))
	local settingKey = Quote.trim(noctalia.getConfig("api_key"))
	local resolvedKey = settingKey
	if environmentKey ~= "" then
		resolvedKey = environmentKey
	end

	return resolvedSymbol, resolvedKey, resolveRefreshIntervalMs()
end

local function publishFailure(message)
	if
		snapshot ~= nil
		and snapshot.symbol == symbol
		and snapshot.price ~= nil
		and snapshot.percent_change ~= nil
		and snapshot.refreshed_at ~= nil
	then
		publish({
			status = "stale",
			symbol = snapshot.symbol,
			price = snapshot.price,
			percent_change = snapshot.percent_change,
			change = snapshot.change,
			extended_price = snapshot.extended_price,
			extended_change = snapshot.extended_change,
			extended_percent_change = snapshot.extended_percent_change,
			extended_timestamp = snapshot.extended_timestamp,
			refreshed_at = snapshot.refreshed_at,
			error = message,
		})
	else
		publish({
			status = "unavailable",
			symbol = symbol,
			error = message,
		})
	end

	noctalia.log("Stock ticker: " .. message)
end

local requestQuote
local requestRefresh

local function schedulePendingReplacement()
	refreshPending = false
	replacementScheduled = true
	noctalia.setUpdateInterval(MINIMUM_SCHEDULING_INTERVAL_MS)
end

local function clearActiveRequest()
	activeRequestId = nil
	activeRequestGeneration = nil
end

local function finishRequest(requestId, requestGeneration, includeExtended, response)
	if requestId ~= activeRequestId then
		return
	end

	clearActiveRequest()

	if requestGeneration == generation then
		local status = 0
		local payload = nil
		if type(response) == "table" then
			status = tonumber(response.status) or 0
			if type(response.body) == "string" and response.body ~= "" then
				payload = noctalia.json.decode(response.body)
			end
		end

		local requestError = Quote.errorMessage(status, payload)
		local requestSucceeded = type(response) == "table" and response.ok == true and status >= 200 and status < 300
		if not requestSucceeded then
			if includeExtended and Quote.extendedQuotesUnsupported(status, payload) then
				requestQuote(false)
				return
			end
			publishFailure(requestError or "Network request failed")
		elseif payload == nil then
			publishFailure("Invalid JSON response")
		elseif requestError ~= nil then
			publishFailure(requestError)
		else
			local quote, parseError = Quote.parse(payload, symbol)
			if quote == nil then
				publishFailure(parseError or "Malformed quote response")
			else
				publish({
					status = "ready",
					symbol = quote.symbol,
					price = quote.price,
					percent_change = quote.percent_change,
					change = quote.change,
					extended_price = quote.extended_price,
					extended_change = quote.extended_change,
					extended_percent_change = quote.extended_percent_change,
					extended_timestamp = quote.extended_timestamp,
					refreshed_at = os.time(),
				})
				requestSeries(quote.is_market_open)
			end
		end
	end

	if refreshPending then
		schedulePendingReplacement()
	else
		noctalia.setUpdateInterval(refreshIntervalMs)
	end
end

requestQuote = function(includeExtended)
	local requestGeneration = generation
	nextRequestId = nextRequestId + 1
	local requestId = nextRequestId
	activeRequestId = requestId
	activeRequestGeneration = requestGeneration
	local accepted = noctalia.http({
		url = Quote.requestUrl(symbol, apiKey, includeExtended),
		headers = { "Accept: application/json" },
	}, function(response)
		finishRequest(requestId, requestGeneration, includeExtended, response)
	end)

	if not accepted then
		if requestId ~= activeRequestId then
			return
		end

		clearActiveRequest()
		if requestGeneration == generation then
			publishFailure("Could not queue quote request")
		end
		if refreshPending then
			schedulePendingReplacement()
		else
			noctalia.setUpdateInterval(refreshIntervalMs)
		end
	else
		noctalia.setUpdateInterval(REQUEST_WATCHDOG_INTERVAL_MS)
	end
end

requestRefresh = function()
	if activeRequestId ~= nil then
		refreshPending = true
		return
	end
	if replacementScheduled then
		return
	end

	if symbol == "" then
		publish({
			status = "unavailable",
			symbol = symbol,
			error = "Symbol is not configured",
		})
		noctalia.setUpdateInterval(refreshIntervalMs)
		return
	end

	if apiKey == "" then
		publishFailure("API key is not configured")
		noctalia.setUpdateInterval(refreshIntervalMs)
		return
	end

	requestQuote(true)
end

symbol, apiKey, refreshIntervalMs = resolveConfig()
publish({
	status = "loading",
	symbol = symbol,
})
noctalia.setUpdateInterval(refreshIntervalMs)

function update()
	if replacementScheduled and activeRequestId == nil then
		replacementScheduled = false
		requestRefresh()
		return
	end

	if activeRequestId ~= nil then
		local expiredGeneration = activeRequestGeneration
		clearActiveRequest()
		refreshPending = false
		replacementScheduled = false
		if expiredGeneration == generation then
			publishFailure("Quote request timed out")
		end
	end

	requestRefresh()
end

function onConfigChanged()
	local newSymbol, newApiKey, newRefreshIntervalMs = resolveConfig()
	local credentialsChanged = newSymbol ~= symbol or newApiKey ~= apiKey
	local intervalChanged = newRefreshIntervalMs ~= refreshIntervalMs
	if not credentialsChanged and not intervalChanged then
		if snapshot ~= nil then
			publish(snapshot)
		end
		return
	end

	local symbolChanged = newSymbol ~= symbol
	if newApiKey ~= apiKey then
		seriesUnsupported = false
	end
	symbol = newSymbol
	apiKey = newApiKey
	refreshIntervalMs = newRefreshIntervalMs

	if not credentialsChanged then
		if snapshot ~= nil then
			publish(snapshot)
		end
		if activeRequestId == nil and not replacementScheduled then
			noctalia.setUpdateInterval(refreshIntervalMs)
		end
		return
	end

	generation = generation + 1
	activeSeriesRequestId = nil

	if symbolChanged then
		publish({
			status = "loading",
			symbol = symbol,
		})
		seriesFetchedWhileOpen = false
		if seriesSnapshot ~= nil then
			publishSeries({ symbol = symbol, closes = {} })
		end
	end

	requestRefresh()
end

noctalia.state.watch(STATE_REFRESH_REQUEST, function()
	requestRefresh()
end)

function onIpc(event, payload)
	if event == "refresh" then
		requestRefresh()
	elseif event == "open" then
		if symbol == "" then
			noctalia.notifyError("Stock Ticker", "Symbol is not configured")
			return
		end

		if not noctalia.commandExists("xdg-open") then
			noctalia.notifyError("Stock Ticker", "xdg-open is not available")
			return
		end

		local failureNotified = false
		local function notifyOpenFailure()
			if not failureNotified then
				failureNotified = true
				noctalia.notifyError("Stock Ticker", "Could not open Yahoo Finance")
			end
		end

		local accepted = noctalia.runAsync({ "xdg-open", Quote.yahooUrl(symbol) }, function(result)
			if result.exitCode ~= 0 then
				notifyOpenFailure()
			end
		end)
		if not accepted then
			notifyOpenFailure()
		end
	end
end
