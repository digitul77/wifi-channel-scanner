import SwiftUI

struct ContentView: View {
    @ObservedObject var scanner: WiFiScannerService

    @State private var language: AppLanguage = .english
    @State private var spectrumBand: WiFiBand = .band5GHz
    @State private var tableBandFilter: BandFilter = .all
    @State private var searchText: String = ""
    @State private var sortOption: SortOption = .signal
    @State private var sortAscending: Bool = false
    @State private var selectedNetworkID: String?

    private var l10n: L10n { L10n(lang: language) }

    private var selectedNetwork: WiFiNetworkItem? {
        guard let id = selectedNetworkID else { return nil }
        return scanner.networks.first(where: { $0.id == id })
    }

    private var filteredNetworks: [WiFiNetworkItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let matching = scanner.networks.filter { net in
            guard tableBandFilter.matches(net.band) else { return false }
            guard !query.isEmpty else { return true }

            let name = net.displayName(locationAuthorized: scanner.isLocationAuthorized, l10n: l10n).lowercased()
            let bssid = (net.bssid ?? "").lowercased()
            let ch = "\(net.channel)"
            let sec = net.security.lowercased()
            return name.contains(query) || bssid.contains(query) || ch.contains(query) || sec.contains(query)
        }

        return matching.sorted { lhs, rhs in
            let ascending: Bool
            switch sortOption {
            case .signal:
                if lhs.rssi != rhs.rssi {
                    ascending = lhs.rssi < rhs.rssi
                } else {
                    ascending = lhs.channel < rhs.channel
                }
            case .channel:
                if lhs.band.sortOrder != rhs.band.sortOrder {
                    ascending = lhs.band.sortOrder < rhs.band.sortOrder
                } else if lhs.channel != rhs.channel {
                    ascending = lhs.channel < rhs.channel
                } else {
                    ascending = lhs.rssi > rhs.rssi
                }
            case .ssid:
                let lName = lhs.displayName(locationAuthorized: scanner.isLocationAuthorized, l10n: l10n)
                let rName = rhs.displayName(locationAuthorized: scanner.isLocationAuthorized, l10n: l10n)
                let cmp = lName.localizedCaseInsensitiveCompare(rName)
                if cmp != .orderedSame {
                    ascending = cmp == .orderedAscending
                } else {
                    ascending = lhs.rssi > rhs.rssi
                }
            case .width:
                if lhs.channelWidth.rawValue != rhs.channelWidth.rawValue {
                    ascending = lhs.channelWidth.rawValue < rhs.channelWidth.rawValue
                } else {
                    ascending = lhs.rssi > rhs.rssi
                }
            }
            return sortAscending ? ascending : !ascending
        }
    }

    private func countForBand(_ band: WiFiBand) -> Int {
        scanner.networks.filter { $0.band == band }.count
    }

    var body: some View {
        VStack(spacing: 12) {
            topToolbar
            currentConnectionBar

            if !scanner.isLocationAuthorized {
                locationPermissionBanner
            }

            if let err = scanner.localizedErrorMessage(l10n: l10n) {
                errorBanner(err)
            }

            // Upper section: Spectrum Graph + Channel Summary
            HStack(alignment: .top, spacing: 12) {
                spectrumPanel
                ChannelSummaryView(
                    band: spectrumBand,
                    recommendations: scanner.recommendations(for: spectrumBand),
                    topPicks: scanner.topRecommendedChannels(for: spectrumBand, limit: 3),
                    l10n: l10n
                )
                .frame(width: 350)
            }
            .frame(minHeight: 315, maxHeight: 385)

            // Lower section: Nearby Networks Table + Network Detail
            HStack(alignment: .top, spacing: 12) {
                networksTablePanel
                NetworkDetailView(
                    network: selectedNetwork,
                    locationAuthorized: scanner.isLocationAuthorized,
                    l10n: l10n
                )
                .frame(width: 350)
            }
            .frame(minHeight: 260, maxHeight: .infinity)
        }
        .padding(14)
        .frame(minWidth: 1060, minHeight: 720)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            scanner.startInitialScan()
        }
        .onChange(of: scanner.networks) { _, newNetworks in
            // Auto-switch spectrum band on first scan if current band is empty and another band has APs
            if !newNetworks.contains(where: { $0.band == spectrumBand }) {
                if newNetworks.contains(where: { $0.band == .band5GHz }) {
                    spectrumBand = .band5GHz
                } else if newNetworks.contains(where: { $0.band == .band24GHz }) {
                    spectrumBand = .band24GHz
                } else if newNetworks.contains(where: { $0.band == .band6GHz }) {
                    spectrumBand = .band6GHz
                }
            }
        }
    }

    // MARK: - Top Toolbar

    private var topToolbar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "wifi")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(Color.accentColor)
                Text(l10n.appTitle)
                    .font(.title2.weight(.bold))
            }

            Spacer()

            // Language Picker
            Picker("", selection: $language) {
                ForEach(AppLanguage.allCases) { lang in
                    Text(lang.shortLabel).tag(lang)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 90)

            Divider().frame(height: 20)

            // Auto-scan controls
            Toggle(l10n.autoScan, isOn: $scanner.autoScanEnabled)
                .toggleStyle(.switch)
                .controlSize(.small)

            if scanner.autoScanEnabled {
                Picker("", selection: $scanner.autoScanInterval) {
                    Text("3s").tag(3.0)
                    Text("5s").tag(5.0)
                    Text("10s").tag(10.0)
                    Text("15s").tag(15.0)
                    Text("30s").tag(30.0)
                }
                .labelsHidden()
                .frame(width: 64)
            }

            // Export CSV
            Button {
                scanner.exportCSV(l10n: l10n)
            } label: {
                Label(l10n.exportCSV, systemImage: "square.and.arrow.up")
            }
            .disabled(scanner.networks.isEmpty)

            // Scan Now
            Button {
                scanner.scanNow()
            } label: {
                HStack(spacing: 6) {
                    if scanner.isScanning {
                        ProgressView()
                            .controlSize(.small)
                            .scaleEffect(0.75)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                    Text(scanner.isScanning ? l10n.scanning : l10n.scanNow)
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(scanner.isScanning)
            .keyboardShortcut("r", modifiers: .command)
        }
    }

    // MARK: - Current Connection Bar

    private var currentConnectionBar: some View {
        HStack(spacing: 16) {
            if let current = scanner.currentConnection, current.powerOn, let ch = current.channel {
                HStack(spacing: 8) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 8, height: 8)
                    Text(l10n.connected)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(current.ssid ?? (scanner.isLocationAuthorized ? l10n.hiddenNetwork : l10n.redactedSSID))
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)

                    if let standard = current.shortStandardLabel {
                        Text(standard)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Color.accentColor)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(Color.accentColor.opacity(0.14), in: Capsule())
                            .help(current.phyMode ?? standard)
                    }
                }

                Divider().frame(height: 16)

                HStack(spacing: 14) {
                    statChip(label: l10n.bandLabel, value: "\(current.band.displayName) • Ch \(ch)")
                    if let width = current.channelWidth {
                        statChip(label: l10n.bandwidthLabel, value: width.label)
                    }
                    if let rssi = current.rssi {
                        statChip(label: l10n.signalLabel, value: "\(rssi) dBm")
                    }
                    if let speed = current.transmitRateMbps {
                        statChip(label: l10n.linkSpeed, value: "\(Int(round(speed))) Mbps")
                    }
                }
            } else {
                HStack(spacing: 8) {
                    Circle()
                        .fill(Color.secondary.opacity(0.5))
                        .frame(width: 8, height: 8)
                    Text(l10n.notConnected)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            HStack(spacing: 14) {
                statChip(label: l10n.networksFound, value: "\(scanner.networks.count)")
                if let updated = scanner.lastUpdated {
                    statChip(
                        label: l10n.lastUpdated,
                        value: updated.formatted(date: .omitted, time: .standard)
                    )
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private func statChip(label: String, value: String) -> some View {
        HStack(spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.monospacedDigit().weight(.semibold))
        }
    }

    // MARK: - Banners

    private var locationPermissionBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "location.slash.fill")
                .font(.title3)
                .foregroundStyle(.orange)

            VStack(alignment: .leading, spacing: 2) {
                Text(l10n.locationBannerTitle)
                    .font(.subheadline.weight(.semibold))
                Text(l10n.locationBannerMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button(l10n.requestPermission) {
                scanner.requestLocationPermission()
            }
            .controlSize(.small)

            Button(l10n.openSettings) {
                scanner.openLocationSettings()
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
            .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.orange.opacity(0.35), lineWidth: 1)
        )
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
            Text(message)
                .font(.subheadline.weight(.medium))
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Color.red.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.red.opacity(0.35), lineWidth: 1)
        )
    }

    // MARK: - Spectrum Panel

    private var spectrumPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(l10n.channelSpectrumTitle)
                    .font(.headline)

                Spacer()

                HStack(spacing: 6) {
                    bandTabButton(.band24GHz)
                    bandTabButton(.band5GHz)
                    bandTabButton(.band6GHz)
                }
            }

            ChannelSpectrumView(
                band: spectrumBand,
                networks: scanner.networks,
                selectedNetworkID: $selectedNetworkID,
                locationAuthorized: scanner.isLocationAuthorized,
                l10n: l10n
            )
        }
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private func bandTabButton(_ band: WiFiBand) -> some View {
        let isSelected = spectrumBand == band
        let count = countForBand(band)
        return Button {
            spectrumBand = band
        } label: {
            HStack(spacing: 5) {
                Text(band.displayName)
                    .font(.caption.weight(.semibold))
                Text("\(count)")
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(
                        isSelected ? Color.white.opacity(0.24) : Color.secondary.opacity(0.16),
                        in: Capsule()
                    )
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                isSelected ? Color.accentColor : Color.primary.opacity(0.05),
                in: Capsule()
            )
            .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Networks Table Panel

    private var networksTablePanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header + Search + Filters
            HStack(spacing: 10) {
                Label(l10n.nearbyNetworksTitle, systemImage: "list.bullet.rectangle")
                    .font(.headline)

                Text("\(filteredNetworks.count)")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.secondary.opacity(0.14), in: Capsule())

                Spacer()

                // Search bar
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                    TextField(l10n.searchPlaceholder, text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.caption)
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                                .font(.caption)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7))
                .frame(width: 220)
            }

            // Band filter & Sort row
            HStack(spacing: 8) {
                Picker("", selection: $tableBandFilter) {
                    ForEach(BandFilter.allCases) { filter in
                        Text(filter.label(l10n: l10n)).tag(filter)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 300)

                Spacer()

                HStack(spacing: 6) {
                    Text(l10n.sortBy)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Picker("", selection: $sortOption) {
                        ForEach(SortOption.allCases) { option in
                            Text(option.label(l10n: l10n)).tag(option)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 155)

                    Button {
                        sortAscending.toggle()
                    } label: {
                        Image(systemName: sortAscending ? "arrow.up" : "arrow.down")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            // Table column headers
            HStack(spacing: 8) {
                Text("SSID / BSSID")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(l10n.bandLabel)
                    .frame(width: 58, alignment: .leading)
                Text("Channel")
                    .frame(width: 62, alignment: .trailing)
                Text(l10n.bandwidthLabel)
                    .frame(width: 62, alignment: .trailing)
                Text(l10n.signalLabel)
                    .frame(width: 96, alignment: .trailing)
                Text(l10n.standardLabel)
                    .frame(width: 118, alignment: .leading)
                Text(l10n.securityLabel)
                    .frame(width: 108, alignment: .leading)
            }
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)

            Divider()

            ScrollView {
                LazyVStack(spacing: 3) {
                    ForEach(filteredNetworks) { net in
                        networkRow(net)
                    }
                }
            }
        }
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    private func networkRow(_ net: WiFiNetworkItem) -> some View {
        let isSelected = selectedNetworkID == net.id

        return HStack(spacing: 8) {
            // Color indicator + SSID / BSSID
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(net.color)
                    .frame(width: 4, height: 26)

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text(net.displayName(locationAuthorized: scanner.isLocationAuthorized, l10n: l10n))
                            .font(.subheadline.weight(net.isCurrentConnection ? .semibold : .medium))
                            .lineLimit(1)

                        if net.isCurrentConnection {
                            Text(l10n.activeBadge)
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.green)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Color.green.opacity(0.16), in: Capsule())
                        }
                    }

                    Text(net.displayBSSID(locationAuthorized: scanner.isLocationAuthorized, l10n: l10n))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(net.band.shortName)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 58, alignment: .leading)

            HStack(spacing: 3) {
                Text("\(net.channel)")
                    .font(.caption.monospacedDigit().weight(.semibold))
                if net.isDFS {
                    Text("DFS")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.orange)
                }
            }
            .frame(width: 62, alignment: .trailing)

            Text(net.channelWidth.label)
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 62, alignment: .trailing)

            HStack(spacing: 6) {
                SignalBarsView(bars: net.signalBars, color: net.signalColor)
                Text("\(net.rssi) dBm")
                    .font(.caption.monospacedDigit().weight(.semibold))
                    .foregroundStyle(net.signalColor)
                    .frame(width: 58, alignment: .trailing)
            }
            .frame(width: 96, alignment: .trailing)

            Text(net.phyMode)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: 118, alignment: .leading)

            Text(net.security)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: 108, alignment: .leading)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            isSelected
                ? Color.accentColor.opacity(0.16)
                : (net.isCurrentConnection ? Color.green.opacity(0.06) : Color.clear),
            in: RoundedRectangle(cornerRadius: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? Color.accentColor.opacity(0.6) : Color.clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            selectedNetworkID = net.id
            if net.band != .unknown {
                spectrumBand = net.band
            }
        }
    }
}
