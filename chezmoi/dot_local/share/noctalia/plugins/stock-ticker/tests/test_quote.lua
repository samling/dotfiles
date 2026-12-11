local Quote = dofile("lib/quote.luau")

local function assertEqual(actual, expected)
	assert(actual == expected, string.format("expected %s, got %s", tostring(expected), tostring(actual)))
end

assertEqual(Quote.trim("  key with space  "), "key with space")
assertEqual(Quote.normalizeSymbol("  nvda  "), "NVDA")
assertEqual(Quote.normalizeSymbol(42), "")

assertEqual(
	Quote.requestUrl("brk/b", "key with space"),
	"https://api.twelvedata.com/quote?symbol=BRK%2FB&apikey=key%20with%20space&prepost=true"
)
assertEqual(Quote.requestUrl("A%B", "k%y", false), "https://api.twelvedata.com/quote?symbol=A%25B&apikey=k%25y")
assertEqual(Quote.requestUrl("", "key"), nil)
assertEqual(Quote.requestUrl("NVDA", ""), nil)

local parsed, parseError = Quote.parse({
	symbol = "NVDA",
	close = "119.43",
	previous_close = "116.62",
	change = "2.81",
	percent_change = "2.41",
	extended_price = "120.05",
	extended_change = "0.62",
	extended_percent_change = "0.52",
	extended_timestamp = 1700000000,
}, "NVDA")
assertEqual(parseError, nil)
assertEqual(parsed.symbol, "NVDA")
assertEqual(parsed.price, 119.43)
assertEqual(parsed.percent_change, 2.41)
assertEqual(parsed.change, 2.81)
assertEqual(parsed.extended_price, 120.05)
assertEqual(parsed.extended_change, 0.62)
assertEqual(parsed.extended_percent_change, 0.52)
assertEqual(parsed.extended_timestamp, 1700000000)

local derivedChange, derivedError = Quote.parse({
	symbol = "NVDA",
	close = "119.43",
	previous_close = "116.62",
	percent_change = "2.41",
}, "NVDA")
assertEqual(derivedError, nil)
assert(math.abs(derivedChange.change - 2.81) < 0.001)

local invalidSymbol, invalidSymbolError = Quote.parse({
	status = "error",
	code = 400,
	message = "Invalid symbol",
}, "NVDA")
assertEqual(invalidSymbol, nil)
assertEqual(invalidSymbolError, "Invalid symbol")

local mismatched, mismatchedError = Quote.parse({
	symbol = "AMD",
	close = "119.43",
	percent_change = "2.41",
}, "NVDA")
assertEqual(mismatched, nil)
assertEqual(mismatchedError, "Quote response did not match NVDA")

local malformedPayloads = {
	{ symbol = "NVDA", close = "not a price", percent_change = "2.41" },
	{ symbol = "NVDA", close = "119.43" },
	{ close = "119.43", percent_change = "2.41" },
	{ symbol = "NVDA", close = math.huge, percent_change = "2.41" },
	{ symbol = "NVDA", close = -math.huge, percent_change = "2.41" },
	{ symbol = "NVDA", close = 0 / 0, percent_change = "2.41" },
	{ symbol = "NVDA", close = "119.43", percent_change = math.huge },
}

for _, payload in ipairs(malformedPayloads) do
	local malformed, malformedError = Quote.parse(payload, "NVDA")
	assertEqual(malformed, nil)
	assertEqual(malformedError, "Malformed quote response")
end

local malformed, malformedError = Quote.parse("not a payload", "NVDA")
assertEqual(malformed, nil)
assertEqual(malformedError, "Malformed quote response")

assertEqual(Quote.errorMessage(0, nil), "Network request failed")
assertEqual(Quote.errorMessage(401, nil), "Authentication failed")
assertEqual(Quote.errorMessage(429, nil), "Rate limit reached")
assertEqual(Quote.errorMessage(503, nil), "Quote request failed (HTTP 503)")
assertEqual(Quote.errorMessage(200, { status = "error", message = "invalid api key" }), "Authentication failed")
assertEqual(Quote.errorMessage(429, { message = "invalid api key" }), "Authentication failed")
assertEqual(Quote.errorMessage(200, { status = "error", message = "rate limit exceeded" }), "Rate limit reached")
assertEqual(Quote.errorMessage(0, { status = "error", message = "symbol not found" }), "Invalid symbol")
assertEqual(
	Quote.errorMessage(404, {
		status = "error",
		code = 404,
		message = "**symbol** or **figi** parameter is missing or invalid",
	}),
	"Invalid symbol"
)
assertEqual(
	Quote.errorMessage(200, { status = "error", message = "Request could not be completed" }),
	"Provider rejected the request"
)
assertEqual(
	Quote.errorMessage(200, {
		status = "error",
		message = "The symbol was accepted, but exchange parameter is missing or invalid",
	}),
	"Provider rejected the request"
)

assertEqual(Quote.extendedQuotesUnsupported(403, nil), true)
assertEqual(
	Quote.extendedQuotesUnsupported(200, { status = "error", code = 403, message = "upgrade required for prepost" }),
	true
)
assertEqual(Quote.extendedQuotesUnsupported(200, { status = "error", message = "invalid api key" }), false)
assertEqual(Quote.extendedQuotesUnsupported(503, nil), false)

assertEqual(Quote.formatPrice(119.4), "$119.40")
assertEqual(Quote.formatPercent(2.4), "+2.40%")
assertEqual(Quote.formatPercent(-2.4), "-2.40%")
assertEqual(Quote.formatPercent(0), "+0.00%")
assertEqual(Quote.formatPercent(-0.0), "+0.00%")
assertEqual(Quote.formatDollar(2.4), "+$2.40")
assertEqual(Quote.formatDollar(-2.4), "-$2.40")
assertEqual(Quote.formatDollar(0), "+$0.00")
assertEqual(Quote.formatDollar(-0.0), "+$0.00")

assertEqual(Quote.movement(2.4), "gain")
assertEqual(Quote.movement(-2.4), "loss")
assertEqual(Quote.movement(0), "neutral")

assertEqual(Quote.yahooUrl("brk/b"), "https://finance.yahoo.com/quote/BRK%2FB")

assertEqual(
	Quote.seriesUrl(" nvda ", " key "),
	"https://api.twelvedata.com/time_series?symbol=NVDA&interval=5min&outputsize=78&apikey=key"
)
assertEqual(Quote.seriesUrl("", "key"), nil)
assertEqual(
	Quote.parse({ symbol = "NVDA", close = "1", percent_change = "0", is_market_open = true }).is_market_open,
	true
)

-- Only the newest day's bars are kept, oldest first, regardless of response order.
local series = assert(Quote.parseSeries({
	meta = { symbol = "NVDA" },
	values = {
		{ datetime = "2026-12-09 09:40:00", close = "102.5" },
		{ datetime = "2026-12-09 09:30:00", close = "101" },
		{ datetime = "2026-12-09 09:35:00", close = "bad" },
		{ datetime = "2026-12-08 15:55:00", close = "99" },
	},
	status = "ok",
}, "nvda"))
assertEqual(series.symbol, "NVDA")
assertEqual(series.date, "2026-12-09")
assertEqual(#series.closes, 2)
assertEqual(series.closes[1], 101)
assertEqual(series.closes[2], 102.5)
assertEqual(
	select(2, Quote.parseSeries({ meta = { symbol = "AMD" }, values = {} }, "NVDA")),
	"Series response did not match NVDA"
)
assertEqual(select(2, Quote.parseSeries({ meta = { symbol = "NVDA" }, values = {} }, "NVDA")), "Empty series response")
assertEqual(
	select(2, Quote.parseSeries({ status = "error", message = "Invalid API key" }, "NVDA")),
	"Authentication failed"
)

assertEqual(series.start_time, "9:30")
assertEqual(series.end_time, "9:40")
assertEqual(series.timezone, nil)
local eastern = assert(Quote.parseSeries({
	meta = { symbol = "NVDA", exchange_timezone = "America/New_York" },
	values = { { datetime = "2026-12-09 15:55:00", close = "1" } },
}, "NVDA"))
assertEqual(eastern.timezone, "ET")
assertEqual(eastern.end_time, "15:55")

local chart = Quote.chartValues({ 100, 110, 105 }, 95)
assertEqual(#chart.values, 3)
assertEqual(#chart.reference, 3)
assertEqual(chart.low, 95)
assertEqual(chart.high, 110)
assert(math.abs(chart.reference[1] - 0.08) < 1e-9)
assert(math.abs(chart.values[2] - 0.92) < 1e-9)
for _, value in ipairs(chart.values) do
	assert(value >= 0 and value <= 1)
end
local flat = Quote.chartValues({ 50 }, 50)
assertEqual(#flat.values, 2)
assertEqual(flat.values[1], 0.5)
assertEqual(Quote.chartValues({}, 50), nil)

print("quote tests passed")
