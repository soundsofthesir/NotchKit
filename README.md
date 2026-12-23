# NotchKit

Free, open-source macOS app that turns your MacBook's notch into a pull-down developer dashboard. 42 built-in widgets, 13 of which are specifically for dev workflows. Extensible with a plugin system — build your own widgets with HTML/CSS/JS.

Built with SwiftUI. Zero dependencies. MIT licensed.

## Why

I wanted to glance up at my notch and see my running Docker containers, which tmux sessions are active, whether my ports are in use, what git branch I'm on. I wanted Kubernetes pod status while I'm debugging, a quick `top` without switching to terminal, cron jobs at a glance.

So I built it, and made it open source with a plugin system so anyone can extend it. Any web developer can create a widget: it's a folder with `manifest.json` and `index.html`.

## What it does

Hover over the notch (or press `Option+N`) and a nook expands downward with a horizontal strip of widgets. Cmd-drag to reorder, cmd-drag an edge to resize. Lock it open or let it auto-close.

When closed, widgets with live activity support show compact indicators flanking the notch — currently playing track, next calendar event, CPU load, weather.

### Developer Tools

- **Tmux Sessions** — see active sessions, attach with a click
- **Docker Containers** — running/stopped status, start/stop controls
- **SSH Connect** — saved connections, quick launch
- **Port Monitor** — what's listening on which ports
- **Git Status** — branch, changed files, recent commits, stage/commit/push from the widget
- **Homebrew** — outdated packages, quick upgrade
- **Process Top** — CPU/memory hogs at a glance
- **Kubernetes Pods** — pod status across contexts
- **Background Jobs** — running background processes
- **Cron & Agents** — launchd agents and cron jobs
- **Network Debug** — DNS, ping, active connections
- **Claude Code Usage** — real-time 5-hour rate-limit consumption and reset timer from statusline cache
- **USB-C Cable Inspector** — live e-marker inspection, link speed (USB 2.0 / SuperSpeed / Thunderbolt), and PD current limits via direct IOKit access

### Everything else

**Productivity** — Calendar, Clipboard History, Notes, To-Do List, Pomodoro, World Clock, Countdown, Color Picker, Currency Converter, Stocks, Habit Tracker

**Media** — Media Player (Spotify, Apple Music, YouTube, anything using MediaRemote), File Tray

**System** — System Stats (CPU/RAM/disk sparklines), Quick Toggles (8 real toggles, reorderable), Proxy Tools, Tailscale, Hotspot, Mirror, Weather, Quick Apps, Shortcuts, Battery, Audio Switcher, Bluetooth, Focus Mode, Remote Desktop, ProtonVPN, Network Monitor

Enable what you use, disable the rest.

### Notch Ambient Displays

- **Notch Label** — customizable floating metric (CPU %, free RAM, disk space, battery %, uptime) anchored directly beside the notch with user-defined formatting templates, fonts, weights, and colors
- **Claude Usage Line** — subtle visual line along the bottom of the notch tracking active Anthropic rate-limit usage
- **Live Activity Flanks** — compact status indicators on the left and right ears of the notch when closed

### Interaction

- **Hover** over the notch to open (configurable enter/exit delays and hit-zone sensitivity)
- **Option+N** — global hotkey
- **Cmd+drag** — reorder widgets
- **Cmd+drag edge** — resize individual widgets (grid-snapped)
- **Swipe** — horizontal for media skip, vertical to open/close
- **Lock icon** — keep the nook pinned open
- **Scroll memory** — reopens where you left off, with a configurable timer

### Appearance

Five presets: Default, Minimal, Cozy, Dense, Glassmorphic. Every visual property has its own slider — corner radius, opacity, spacing, padding, shadow intensity. OLED mode forces true `#000000` for power savings.

## Requirements

- macOS 14.6+
- MacBook with a notch (or enable non-notch mode in settings)
- Accessibility permission (global hotkey + media keys), Calendar, Camera (Mirror widget), Location (Weather)

## Building from source

```bash
git clone https://github.com/soundsofthesir/NotchKit.git
cd NotchKit
brew install xcodegen   # if you don't have it
xcodegen generate
open NotchKit.xcodeproj
# Cmd+R
```

No SPM packages, no CocoaPods, no Carthage. Pure Apple frameworks.

---

# Building Plugins

This is the part I'm most excited about. NotchKit has a plugin system that lets anyone build widgets with HTML, CSS, and JavaScript. No Xcode, no Swift, no signing certificates. Your widget runs in a WKWebView inside the nook grid, identical to built-in widgets. Users can't tell the difference.

## Quick start

A plugin is a folder with the `.nookwidget` extension containing two files:

```
MyWidget.nookwidget/
  manifest.json     <- metadata
  index.html        <- your widget
```

Drop it into `~/Library/Application Support/NotchKit/Plugins/` and restart. It shows up in Settings > Widgets.

## The manifest

```json
{
  "format": "web",
  "formatVersion": 1,
  "identifier": "com.yourname.widgetname",
  "name": "My Widget",
  "version": "1.0.0",
  "author": "Your Name",
  "description": "What it does in one sentence",
  "systemImage": "star.fill",
  "category": "productivity",
  "defaultCells": 2,
  "minCells": 1,
  "maxCells": 4,
  "permissions": [],
  "settings": false
}
```

### Field reference

| Field | Required | Notes |
|-------|----------|-------|
| `format` | No | `"web"` (default) or `"native"` (not yet supported) |
| `formatVersion` | No | Schema version, currently `1` |
| `identifier` | **Yes** | Reverse-domain style, must be unique. Don't change it after release — it's the key for persisted user preferences. |
| `name` | **Yes** | Display name in the UI |
| `version` | **Yes** | Semver string |
| `author` | **Yes** | Your name or handle |
| `description` | No | One-liner shown in the plugins gallery |
| `systemImage` | No | Any [SF Symbol](https://developer.apple.com/sf-symbols/) name. Defaults to `puzzlepiece.extension` |
| `category` | No | `productivity`, `media`, `system`, `developer`, or `community` (default) |
| `defaultCells` | No | Initial width in grid cells (1 cell = 96px). Default: `2` |
| `minCells` / `maxCells` | No | Resize bounds. Defaults: `1` / `6` |
| `permissions` | No | Array of strings — see [Permissions](#permissions) |
| `settings` | No | Set `true` if you include a `settings.html` file |
| `liveActivity` | No | Reserved for future use |
| `homepage` | No | URL to your repo or site |
| `license` | No | License identifier (e.g. `"MIT"`) |

## The JavaScript bridge

Your `index.html` gets a `nookkit` global object injected before your code runs. This is your only interface to the host app — everything goes through `nookkit`.

### Identity and context

```javascript
nookkit.identifier   // "com.yourname.widgetname"

nookkit.context      // { isExpanded: false, availableWidth: 192, availableHeight: 340 }

nookkit.theme        // { colorScheme: "dark", accentColor: "#007AFF" }
```

`context` updates on resize and nook expand. `theme` reflects system appearance.

### Lifecycle

```javascript
nookkit.onActivate(() => {
  // Widget became visible. Start timers, fetch data, etc.
});

nookkit.onDeactivate(() => {
  // Widget is being hidden. Clean up.
});

nookkit.onResize((ctx) => {
  // { isExpanded, availableWidth, availableHeight }
});

nookkit.onThemeChange((theme) => {
  // { colorScheme: "dark"|"light", accentColor: "#..." }
});
```

You can register multiple callbacks per event.

### Storage

Scoped to your widget's identifier. Persists across restarts. Stored in UserDefaults under `plugin.<your-identifier>.<key>`.

```javascript
await nookkit.storage.set("lastFetched", Date.now());

const ts = await nookkit.storage.get("lastFetched");
// Returns the value, or null if not set

await nookkit.storage.remove("lastFetched");
```

All storage calls return promises. They're async because they cross the JS-Swift bridge, but they resolve instantly.

### Network

Requires `"network"` in your manifest's `permissions` array. Without it, `nookkit.fetch` rejects immediately.

```javascript
const res = await nookkit.fetch("https://api.example.com/data", {
  method: "GET",
  headers: { "Authorization": "Bearer ..." },
});
// res = { status: 200, text: "..." }
```

This bridges to `URLSession` on the Swift side. Response is `{ status, text }`. Parse JSON yourself with `JSON.parse(res.text)`.

Options: `method` (default `"GET"`), `headers` (key/value object), `body` (string).

### Open URLs

```javascript
nookkit.openURL("https://github.com/yourname/yourwidget");
```

Opens in the default browser. No permission required.

## Permissions

Declare in the manifest. Users see these before installing.

| Permission | What it unlocks |
|-----------|----------------|
| `network` | `nookkit.fetch()` can make HTTP requests |
| `notifications` | Post macOS notifications (coming soon) |
| `clipboard` | Read/write the system pasteboard (coming soon) |

Less permissions = more trust. If you don't need network, don't ask for it.

## Widget settings

For configurable widgets, create `settings.html` alongside `index.html` and set `"settings": true` in the manifest:

```
MyWidget.nookwidget/
  manifest.json
  index.html          <- main widget view
  settings.html       <- settings panel (shown in Settings > Widgets > your widget)
  style.css           <- optional, shared styles
```

`settings.html` gets the same `nookkit` bridge. Use shared storage:

```javascript
// settings.html
document.getElementById("refresh-interval").addEventListener("change", (e) => {
  nookkit.storage.set("refreshInterval", e.target.value);
});

// index.html
const interval = await nookkit.storage.get("refreshInterval") || 60;
```

## Styling tips

The nook is dark and compact. Some ground rules:

- **Transparent background** — the WKWebView is transparent. Don't set a bg color unless you mean to.
- **System font** — `-apple-system, BlinkMacSystemFont, sans-serif`
- **White text** — `rgba(255, 255, 255, 0.85)` for primary, lower opacity for secondary
- **Small type** — 11px body, 9-10px labels, 12-13px headings
- **No scrollbars** — `overflow: hidden` on body
- **Grid-aware** — 1 cell = 96px. Design for `defaultCells` but handle resize between `minCells` and `maxCells`

Base CSS:

```css
* { margin: 0; padding: 0; box-sizing: border-box; }
html, body {
  height: 100%;
  background: transparent;
  font-family: -apple-system, BlinkMacSystemFont, sans-serif;
  color: rgba(255, 255, 255, 0.85);
  overflow: hidden;
  user-select: none;
  -webkit-user-select: none;
}
```

## Distribution

Three install paths:

1. **Manual** — drop `.nookwidget` folder into `~/Library/Application Support/NotchKit/Plugins/`
2. **Double-click** — NotchKit is the registered handler for `.nookwidget`. Shows a confirmation dialog.
3. **URL scheme** — `notchkit://install?url=https://example.com/MyWidget.nookwidget.zip` for one-click install links

Zip your `.nookwidget` folder, host it on GitHub releases or wherever. Done.

## Example: Hello World

Ships with NotchKit. A click counter with persistence.

**manifest.json:**
```json
{
  "format": "web",
  "formatVersion": 1,
  "identifier": "com.notchkit.examples.helloworld",
  "name": "Hello World",
  "version": "1.0.0",
  "author": "NotchKit",
  "description": "A minimal example web widget demonstrating theme integration",
  "systemImage": "hand.wave",
  "category": "community",
  "defaultCells": 1,
  "minCells": 1,
  "maxCells": 3,
  "permissions": [],
  "settings": false
}
```

**index.html:**
```html
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<style>
  * { margin: 0; padding: 0; box-sizing: border-box; }
  html, body {
    height: 100%;
    background: transparent;
    font-family: -apple-system, BlinkMacSystemFont, sans-serif;
    color: rgba(255, 255, 255, 0.85);
    overflow: hidden;
    user-select: none;
  }
  body {
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    padding: 12px;
  }
  .title { font-size: 11px; font-weight: 600; opacity: 0.9; }
  .counter {
    font-size: 20px;
    font-weight: 700;
    margin-top: 8px;
    cursor: pointer;
    transition: transform 0.15s ease;
  }
  .counter:hover { transform: scale(1.1); }
  .counter:active { transform: scale(0.95); }
</style>
</head>
<body>
  <div class="title">Hello World</div>
  <div class="counter" id="counter">0</div>
  <script>
    let count = 0;
    const el = document.getElementById('counter');

    nookkit.storage.get('count').then(val => {
      if (val !== null) { count = Number(val); el.textContent = count; }
    });

    el.addEventListener('click', () => {
      count++;
      el.textContent = count;
      nookkit.storage.set('count', count);
    });
  </script>
</body>
</html>
```

## Example: API widget

A widget that hits a REST API. Shows GitHub star count for a repo.

**manifest.json:**
```json
{
  "format": "web",
  "identifier": "com.yourname.github-stars",
  "name": "GitHub Stars",
  "version": "1.0.0",
  "author": "You",
  "description": "Shows star count for a GitHub repo",
  "systemImage": "star",
  "defaultCells": 1,
  "permissions": ["network"],
  "settings": false
}
```

**index.html:**
```html
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<style>
  * { margin: 0; padding: 0; box-sizing: border-box; }
  html, body {
    height: 100%; background: transparent; overflow: hidden;
    font-family: -apple-system, sans-serif;
    color: rgba(255, 255, 255, 0.85);
    display: flex; align-items: center; justify-content: center;
  }
  .stars { font-size: 18px; font-weight: 700; }
  .label { font-size: 9px; opacity: 0.4; margin-top: 2px; }
</style>
</head>
<body>
  <div style="text-align: center">
    <div class="stars" id="stars">...</div>
    <div class="label">stars</div>
  </div>
  <script>
    const REPO = "torvalds/linux"; // change this

    async function refresh() {
      try {
        const res = await nookkit.fetch(`https://api.github.com/repos/${REPO}`);
        const data = JSON.parse(res.text);
        document.getElementById('stars').textContent =
          data.stargazers_count.toLocaleString();
      } catch (e) {
        document.getElementById('stars').textContent = '?';
      }
    }

    nookkit.onActivate(() => {
      refresh();
      setInterval(refresh, 300000); // every 5 min
    });
  </script>
</body>
</html>
```

## Roadmap

- **Native plugins** — compiled Swift bundles with full SwiftUI access, for when HTML isn't enough
- **Community registry** — in-app gallery backed by a GitHub-hosted JSON index, so people can browse and install widgets without leaving the app
- **More bridge APIs** — clipboard, notifications, richer theme data
- **CLI tooling** — `nookwidget new`, `nookwidget validate`, `nookwidget package`
- **Hot reload** — file watcher that reloads web widgets on save during development

## Contributing

PRs welcome. The codebase is SwiftUI with zero external dependencies. `xcodegen generate` rebuilds the project file from `project.yml`. Built-in widgets live in `NotchKit/Widget/Widgets/`, plugin infrastructure in `NotchKit/Plugin/`.

If you build a widget, open an issue and I'll link it here.

## License

[MIT](LICENSE)
