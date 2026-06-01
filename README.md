# Heatmap

A lightweight macOS menu bar app that tracks which apps you use and visualises your activity as a GitHub-style heatmap, so you can actually see how productive your days have been.

V1.0.01 HIGASHKITA

---

## What it does

Heatmap runs silently in the menu bar and samples your frontmost application every 30 seconds (configurable). It stores everything locally in a SQLite database — nothing leaves your machine. Open the menu and you get three views:

**Heatmap** — a 52-week grid showing your daily activity intensity, a breakdown of active time by hour of day, and today/this-week totals at a glance. Hover over any cell for 0.5 s to see the exact date and how long you were active that day.

**Apps** — a ranked list of the apps you've used today or this week, with time spent and a colour-coded category tag (Coding, Writing, Comms, Browser, Design) for anything that isn't uncategorised.

**Stats** — today's peak hour, top app, this week's best day, your current streak, and all-time averages.

Clicking the gear icon opens a full settings window with:
- Launch at Login toggle
- Sampling interval (30 s / 1 min / 5 min)
- Per-app category overrides — reassign any tracked app to whichever category fits
- Export all data as a CSV to your Downloads folder
- Delete all data (with a confirmation alert)

---

## Requirements

- macOS 13 Ventura or later
- Xcode 15 or later (to build from source)

No third-party dependencies. The app uses only system frameworks: SwiftUI, AppKit, SQLite3, CoreGraphics, ServiceManagement.

---

## Building

```bash
git clone https://github.com/RishaanJ/heatmap.git
cd Heatmap
open Heatmap.xcodeproj
```

Select the **Heatmap** scheme, choose **My Mac** as the destination, and hit Run (`⌘R`). There is no package manager step — everything is in the repo.

To produce a release build:

```bash
xcodebuild -scheme Heatmap -configuration Release -destination 'platform=macOS' build
```

The `.app` lands in `~/Library/Developer/Xcode/DerivedData/Heatmap-*/Build/Products/Release/`.

---

## Privacy

Everything stays on your device. The app:

- Never makes network requests
- Stores data in `~/Library/Application Support/Heatmap/activity.db`
- Only reads the name and bundle identifier of the frontmost application — it does not read window titles, file names, or any document content
- Uses `CGEventSource` for idle detection (no Accessibility permission needed)

You can export or permanently delete your data at any time from Settings → Data.

---

## Project structure

```
Heatmap/
├── App/
│   ├── HeatmapApp.swift          # @main, MenuBarExtra scene
│   └── AppDelegate.swift         # Activation policy, onboarding gate
├── Database/
│   ├── DatabaseManager.swift     # SQLite actor — open, migrate, write
│   ├── QueryHelpers.swift        # All read queries as actor extension
│   └── ActivityRecord.swift      # Codable record type
├── Tracking/
│   ├── ActivityTracker.swift     # 30s poll, sleep/wake handling
│   ├── AppCategorizer.swift      # Bundle ID → category rules
│   └── AppCategoryOverrides.swift# UserDefaults-backed user overrides
├── Models/
│   ├── DayStats.swift
│   └── AppUsage.swift
└── Views/
    ├── MenuBarView.swift          # Tab bar + tab switching
    ├── HeatmapView.swift          # 52-week grid + hourly chart
    ├── AppsView.swift             # Ranked app list
    ├── StatsView.swift            # Summary stats
    ├── SettingsView.swift         # NavigationSplitView settings
    ├── SettingsWindowController.swift
    ├── TooltipPanel.swift         # Floating NSPanel tooltip
    ├── HourlyBarChart.swift
    ├── Theme.swift                # Colours, heatmap palette
    ├── GridIcon.swift
    ├── MenuBarCallout.swift
    └── OnboardingView.swift
```

---

## Contributing

Pull requests are welcome. A few notes before you open one:

- **No new dependencies.** Keep it system frameworks only.
- **Privacy first.** Don't add anything that reads document content, keystrokes, screenshots, or network activity.
- **Stay lightweight.** The app should be invisible when you're not looking at it — CPU and memory usage matter.
- Run `xcodebuild -scheme Heatmap -destination 'platform=macOS' build` and make sure it compiles clean before submitting.

For larger changes, open an issue first to discuss the approach.

---

## License

MIT.
