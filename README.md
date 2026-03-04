# KDE Plasma 6 Pi-hole Widget (Unofficial)

A KDE Plasma 6 panel widget that displays live Pi-hole DNS query statistics. Includes both total queries and clients statistics with an expandable fullview that shows previous 24h of history that mirrors the Pi-hole admin console. The widget allows for multiple views (1 graph, both, none) as well as API endpoint configuration.

## Features

- **Compact panel view** — two mini bar graphs sit side-by-side in your panel: one for total query history, one for per-client activity.  Clicking either graph opens the full popup.
- **Full popup view** — a resizable scrollable graph with tooltips showing up to 24 hours of 10-minute query buckets, with a time axis, horizontal scrollbar and DNS Disable/Enable button.
- **Query graph** — stacked bars broken down by query type: forwarded (green), cached (blue), blocked (red), and other (grey).
- **Client graph** — stacked bars with one colour per client, sorted by total query volume so the most active clients are always consistently coloured.
- **Auto-reconnect** — if the session expires or the connection drops, the widget retries automatically.
- **Persistent sessions** — session tokens are cached across Plasma restarts so the widget resumes without re-authenticating.

## Requirements

- KDE Plasma 6
- Pi-hole v6 (API v6 required)
- A Pi-hole API password (set in the Pi-hole web interface under Settings → API)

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

1. Right-click the widget on the panel and choose **Configure Pi-hole Widget v2**.
2. Enter your **Pi-hole API URL** (e.g. `http://pi.hole/api`).
3. Enter your **Pi-hole password**.
4. Click **Apply** or **OK**.

The widget will connect immediately and begin displaying data.

## License

GPL-3.0-or-later — see [https://www.gnu.org/licenses/gpl-3.0.html](https://www.gnu.org/licenses/gpl-3.0.html)

## Author

Dave Carey — carvsdriver@gmail.com

I got bored, so I built this.  Also ... I like shiny objects and gabage crowding my panels.
