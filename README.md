# Wi-Fi Channel Scanner (macOS)

Native macOS SwiftUI application for scanning nearby Wi-Fi networks, visualizing channel spectrum occupancy across 2.4 GHz / 5 GHz / 6 GHz bands, analyzing congestion, and recommending the least congested channels.

## Features
- **Real-time Wi-Fi Scanning** via `CoreWLAN` (manual scan + configurable auto-scan interval)
- **Location Services Integration** (`CoreLocation`) to unlock SSID & BSSID display on macOS 14+
- **Interactive Channel Spectrum Chart** (`2.4 GHz`, `5 GHz` with UNII axis breaks & DFS markers, `6 GHz`) with click-to-select curves
- **Channel Recommendations & Congestion Analysis** with scoring for direct and overlapping AP interference
- **Nearby Networks Table & Inspector** with search, band filtering, sorting, signal bars, one-click BSSID copy, and technical details
- **CSV Export** and **Thai / English** UI language switcher

## Project Structure
```text
├── Package.swift
├── build_app.sh
├── Resources/
│   ├── Info.plist
│   ├── PkgInfo
│   └── AppIcon.icns
└── Sources/WiFiChannelScanner/
    ├── WiFiChannelScannerApp.swift
    ├── ContentView.swift
    ├── ChannelSpectrumView.swift
    ├── ChannelSummaryView.swift
    ├── NetworkDetailView.swift
    ├── SignalBarsView.swift
    ├── WiFiScannerService.swift
    ├── Models.swift
    └── Localization.swift
```

## Build & Run

### Build macOS `.app` bundle (Apple Silicon / current arch)
```bash
./build_app.sh
open "dist/Wi-Fi Channel Scanner.app"
```

### Build Universal Binary (`arm64` + `x86_64`)
```bash
./build_app.sh --universal
```

### Run directly with SwiftPM (CLI development)
```bash
swift run
```
> **Note:** To grant Location Services permission on macOS so SSID and BSSID are visible, launch the packaged `.app` bundle (`dist/Wi-Fi Channel Scanner.app`).
