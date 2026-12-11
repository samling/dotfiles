# Stock Ticker

Stock Ticker is a Noctalia bar widget for one US-listed stock or ETF. It shows the configured symbol, latest price, and daily percentage change. One shared service refreshes quotes for all widget bars at the configured interval, which defaults to five minutes. Its dropdown shows regular-session and after-hours price, percentage, and dollar changes, plus an intraday chart of the latest trading day.

## Requirements

- Noctalia plugin API 24
- A free [Twelve Data API key](https://twelvedata.com/register)
- `xdg-open` for the default right-click action
- Extended-hours quotes are requested when supported; if a plan rejects them, regular-session quotes are used instead

## Setup

1. Enable the plugin:

   ```sh
   noctalia msg plugins enable sboynton/stock-ticker
   ```

2. Define the widget in the Noctalia configuration:

   ```toml
   [widget.stock-ticker]
   type = "sboynton/stock-ticker:ticker"
   ```

3. Add `"stock-ticker"` to one existing bar region: `start`, `center`, or `end`. Preserve every item already in that array; add the widget name rather than replacing the existing entries. For example, change:

   ```toml
   [bar.default]
   end = [ "network", "sysmon" ]
   ```

   to:

   ```toml
   [bar.default]
   end = [ "network", "sysmon", "stock-ticker" ]
   ```

4. Provide the Twelve Data key using either the `TWELVE_DATA_API_KEY` environment variable or the **Settings -> Plugins -> Stock Ticker** string setting. A nonempty environment variable takes precedence, with the plugin setting as the fallback.

   For the environment method, `TWELVE_DATA_API_KEY` must be present in the environment inherited by the Noctalia process when it starts. Exporting or changing it in an unrelated shell does not update an already running Noctalia process; restart or relaunch Noctalia after adding, changing, or removing it.

   If a session or service manager starts Noctalia, configure the variable or a protected `EnvironmentFile` there. Keep secrets out of `sam.toml` and version control. The plugin setting is stored in plain configuration, so prefer the environment variable when the configuration must not contain the key.

   Configure the symbol and refresh interval in the same plugin settings. The symbol defaults to `NVDA`; the refresh interval accepts 1–1440 minutes and defaults to 5. Changes to the interval apply to the next scheduled refresh.

5. After manual TOML edits, reload the configuration:

   ```sh
   noctalia msg config-reload
   ```

The dropdown puts the regular-session price and change first, with after-hours quotes in a smaller row below. The footer shows the last successful refresh beside the Refresh button. After a refresh failure, the widget retains the last successful quote as stale data.

The intraday chart plots 5-minute closes for the newest regular session from Twelve Data's `time_series` endpoint, with a faint line at the previous close. The right edge shows the prices at the top and bottom of the plotted range, and the bottom edge shows the first and latest bar times in exchange time, with the previous close between them. It's green on an up day and red on a down day. The series is fetched after each successful quote while the market is open, plus once more after the close, so it costs one extra API credit per refresh during trading hours and nothing overnight or on weekends. Before the open, the chart shows the previous session. If the plan rejects the series request, the chart is hidden until the API key changes.

Extended-hours quotes are requested with `prepost=true`. If the provider rejects that request, the service retries with a regular quote request and the dropdown hides the after-hours section. Some plans that are not documented as supporting `prepost=true` may still accept it and return extended-hours data.

## Actions

Left-click opens a dropdown with regular-session and after-hours details (price, percentage change, and dollar change when available) plus a **Refresh** button. Refresh retries the quote immediately without waiting for the configured interval, including when the initial request failed because the network was not ready. The dropdown closes after selecting Refresh; all ticker widgets share the updated quote. Requests made while a fetch is in progress are coalesced into one follow-up fetch.

Right-click opens the symbol on Yahoo Finance. All gestures can be remapped per widget; existing left-click overrides take precedence over the dropdown. For example, to refresh directly on left-click and disable right-click:

```toml
[widget.stock-ticker.actions]
left = "plugin sboynton/stock-ticker:quotes all refresh"
right = "none"
```

## Development

Run these commands from the plugin directory:

```sh
noctalia plugins lint .
stylua --check service.luau widget.luau panel.luau lib/quote.luau tests/test_quote.lua tests/test_service.lua tests/test_widget.lua tests/test_panel.lua
lua tests/test_quote.lua
lua tests/test_service.lua
lua tests/test_widget.lua
lua tests/test_panel.lua
```

After applying changes to the installed plugin files, disable and re-enable Stock Ticker to reload its code, manifest, and translations. A configuration reload alone may leave the old panel loaded.
