# KDE Plasma 6 Pihole Widget (Unofficial)

An Unofficial KDE Plasma 6 panel widget that displays live Pihole DNS query statistics. Includes both total queries and per-client statistics with an expandable full-view showing the previous 24 hours of history. Supports multiple view modes, a live stats dashboard, and full API configuration.

## Features

- **Compact panel view** — two mini bar graphs sit side-by-side in your panel: one for total query history, one for per-client activity. Clicking either graph opens the full popup. Can also be set to icon-only mode.
- **Full popup — graph view** — scrollable graphs with up to 24 hours of 10-minute buckets, a time axis, horizontal scrollbar, hover tooltips, and a blocking toggle button. Can show the query graph, the client graph, or both stacked.
- **Full popup — stats dashboard** — a 2×2 card grid showing: total queries with a forwarded/cached/blocked/other breakdown; queries blocked with the top blocked domains; percentage blocked; and total domains on blocklists. A live status bar shows queries-per-minute, CPU load, and memory usage, updated every 500 ms.
- **Query graph** — stacked bars broken down by query type: forwarded (green), cached (blue), blocked (red), and other (grey).
- **Client graph** — stacked bars with one colour per client, sorted by total query volume so the most active clients are always consistently coloured.
- **Blocking control** — enable or disable Pihole blocking from the widget with a configurable auto-re-enable timer (10 s, 30 s, 1 min, 5 min, or indefinite).
- **Click-through to admin console** — clicking the stats dashboard or configuring the widget with "open admin console" mode opens the Pihole web interface directly.
- **Auto-reconnect** — if the session expires or the connection drops, the widget retries automatically.
- **Persistent sessions** — session tokens are cached across Plasma restarts so the widget resumes without re-authenticating.

## Requirements

- KDE Plasma 6
- Pihole v6 (API v6 required)
- A Pihole API password (set in the Pihole web interface under Settings → API)

## Known Issues

- Multiple installations on the same desktop create data conflicts.  Only add this to a single panel once beause it's unlikely that I'll fix this.

## Installation

### From source

1. Clone the repository:
   ```bash
   git clone https://bitbucket.org/carvsdriver/pihole-stats-widget-plasma6.git
   cd pihole-stats-widget-plasma6
   ```

2. Run the deploy script:
   ```bash
   ./deploy.sh
   ```
   This removes any previous install, clears the Plasma cache, installs the widget, and restarts plasmashell automatically.

### Manual install

```bash
kpackagetool6 --type Plasma/Applet --install .
```

To update an existing install:

```bash
kpackagetool6 --type Plasma/Applet --upgrade .
```

## Configuration

1. Right-click the widget on the panel and choose **Configure hole Widget**.
2. Enter your **Pihole API URL** (e.g. `http://pi.hole/api`).
3. Enter your **Pihole password**.
4. Click **Apply** or **OK**.

The widget will connect immediately and begin displaying data.

## License

GPL-3.0-or-later — see [https://www.gnu.org/licenses/gpl-3.0.html](https://www.gnu.org/licenses/gpl-3.0.html)

## Author

Dave Carey — carvsdriver@gmail.com

I got bored, so I built this.  Also ... I like shiny objects and gabage crowding my panels.
